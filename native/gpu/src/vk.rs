//! The little of Vulkan this crate needs: one device with a compute queue, one storage buffer,
//! one compute pipeline per problem, and a run cut into short submissions.

use ash::vk;
use std::cell::Cell;
use std::ffi::CStr;
use std::time::Instant;

/// Wall time aimed at for one submission: short enough for the desktop to stay smooth and for a
/// stop to be answered at once, long enough for the submissions' overhead not to count.
const SUBMISSION_SECONDS: f64 = 0.025;
/// A pace is trusted once measured over this long.
const PACE_SECONDS: f64 = 0.1;
/// Of a batch's seconds, how much longer it may take before it goes on with fewer workgroups: few
/// workgroups are hardly faster than twice as many, and a batch cut again near its end is lost.
const OVERRUN: f64 = 0.15;
/// A submission that has not ended by now never will (nanoseconds).
const FENCE_TIMEOUT: u64 = 30_000_000_000;

/// Lanes of a subgroup, where the device lets a pipeline choose: with 32, [CALC] an RX 6800 runs
/// the shader up to a fifth faster than with the 64 its driver picks.
pub const SUBGROUP: u32 = 32;

type Res<T> = Result<T, String>;

fn vk_err(what: &'static str) -> impl Fn(vk::Result) -> String {
    move |e| format!("{what}: {e}")
}

/// What the shaders may use of the device.
#[derive(Clone, Copy, Debug)]
pub struct Limits {
    pub workgroup_memory: u32,
    pub invocations: u32,
    pub workgroups: u32,
    pub buffer_bytes: u64,
}

pub struct Device {
    _entry: ash::Entry,
    instance: ash::Instance,
    device: ash::Device,
    memory: vk::PhysicalDeviceMemoryProperties,
    queue: vk::Queue,
    pool: vk::CommandPool,
    commands: vk::CommandBuffer,
    fence: vk::Fence,
    set_layout: vk::DescriptorSetLayout,
    layout: vk::PipelineLayout,
    descriptors: vk::DescriptorPool,
    set: vk::DescriptorSet,
    subgroups: bool,
    /// Set once the device is lost or hangs. Nothing is asked of it or freed from then on: waiting
    /// for a submission that hangs would never end.
    pub lost: Cell<bool>,
    pub name: String,
    pub limits: Limits,
}

/// A buffer with its memory; `Device::free` releases it.
struct Buffer {
    buffer: vk::Buffer,
    memory: vk::DeviceMemory,
    mapped: *mut f32,
}

impl Device {
    /// The first device that computes, a discrete GPU before an integrated one. `wanted` picks one
    /// by a part of its name instead, and only then may it be a software renderer.
    pub fn open(wanted: Option<&str>) -> Res<Device> {
        // SAFETY: the loader stays loaded for as long as the entry, which the device keeps
        let entry = unsafe { ash::Entry::load() }.map_err(|e| format!("no Vulkan loader: {e}"))?;
        let app = vk::ApplicationInfo::default().application_name(c"polypack").api_version(vk::API_VERSION_1_1);
        // SAFETY: plain instance creation, no layers or extensions
        let instance = unsafe { entry.create_instance(&vk::InstanceCreateInfo::default().application_info(&app), None) }
            .map_err(vk_err("no Vulkan instance"))?;
        match Self::open_on(&instance, wanted) {
            Ok(o) => Ok(Device {
                _entry: entry,
                instance,
                device: o.device,
                memory: o.memory,
                queue: o.queue,
                pool: o.pool,
                commands: o.commands,
                fence: o.fence,
                set_layout: o.set_layout,
                layout: o.layout,
                descriptors: o.descriptors,
                set: o.set,
                subgroups: o.subgroups,
                lost: Cell::new(false),
                name: o.name,
                limits: o.limits,
            }),
            Err(e) => {
                // SAFETY: nothing made from the instance is left
                unsafe { instance.destroy_instance(None) };
                Err(e)
            }
        }
    }

    fn open_on(instance: &ash::Instance, wanted: Option<&str>) -> Res<Opened> {
        // SAFETY: every handle below comes from `instance` or from the device made here
        unsafe {
            let mut choice: Option<(u32, vk::PhysicalDevice, u32, vk::PhysicalDeviceProperties, String)> = None;
            for physical in instance.enumerate_physical_devices().map_err(vk_err("cannot list the devices"))? {
                let props = instance.get_physical_device_properties(physical);
                if props.api_version < vk::API_VERSION_1_1 {
                    continue;
                }
                let name = CStr::from_ptr(props.device_name.as_ptr()).to_string_lossy().into_owned();
                let rank = match props.device_type {
                    vk::PhysicalDeviceType::DISCRETE_GPU => 0,
                    vk::PhysicalDeviceType::INTEGRATED_GPU => 1,
                    vk::PhysicalDeviceType::VIRTUAL_GPU => 2,
                    _ => 3,
                };
                let named = wanted.map(|w| name.to_lowercase().contains(&w.to_lowercase()));
                if named == Some(false) || (named.is_none() && rank == 3) {
                    continue;
                }
                // a family that only computes leaves the desktop's queue alone
                let families = instance.get_physical_device_queue_family_properties(physical);
                let family = (0..families.len())
                    .filter(|&f| families[f].queue_flags.contains(vk::QueueFlags::COMPUTE))
                    .min_by_key(|&f| families[f].queue_flags.contains(vk::QueueFlags::GRAPHICS));
                let Some(family) = family else { continue };
                if choice.as_ref().map_or(true, |c| rank < c.0) {
                    choice = Some((rank, physical, family as u32, props, name));
                }
            }
            let Some((_, physical, family, props, name)) = choice else {
                return Err(match wanted {
                    Some(w) => format!("no Vulkan device named \"{w}\""),
                    None => "no Vulkan GPU".into(),
                });
            };
            let priorities = [0.0f32];
            let queues = [vk::DeviceQueueCreateInfo::default().queue_family_index(family).queue_priorities(&priorities)];
            let subgroups = Self::can_fix_subgroups(instance, physical);
            let extensions = if subgroups { vec![ash::ext::subgroup_size_control::NAME.as_ptr()] } else { Vec::new() };
            let mut control = vk::PhysicalDeviceSubgroupSizeControlFeatures::default().subgroup_size_control(true);
            let mut info = vk::DeviceCreateInfo::default().queue_create_infos(&queues).enabled_extension_names(&extensions);
            if subgroups {
                info = info.push_next(&mut control);
            }
            let device = instance.create_device(physical, &info, None).map_err(vk_err("cannot open the device"))?;
            let l = props.limits;
            let limits = Limits {
                workgroup_memory: l.max_compute_shared_memory_size,
                invocations: l.max_compute_work_group_invocations.min(l.max_compute_work_group_size[0]),
                workgroups: l.max_compute_work_group_count[0],
                buffer_bytes: l.max_storage_buffer_range as u64,
            };
            match Self::objects(&device, family) {
                Ok((pool, commands, fence, set_layout, layout, descriptors, set)) => Ok(Opened {
                    memory: instance.get_physical_device_memory_properties(physical),
                    queue: device.get_device_queue(family, 0),
                    device,
                    pool,
                    commands,
                    fence,
                    set_layout,
                    layout,
                    descriptors,
                    set,
                    subgroups,
                    name,
                    limits,
                }),
                Err(e) => {
                    device.destroy_device(None);
                    Err(e)
                }
            }
        }
    }

    /// Whether pipelines of this device can ask for subgroups of `SUBGROUP` lanes.
    unsafe fn can_fix_subgroups(instance: &ash::Instance, physical: vk::PhysicalDevice) -> bool {
        let extensions = instance.enumerate_device_extension_properties(physical).unwrap_or_default();
        if !extensions.iter().any(|e| CStr::from_ptr(e.extension_name.as_ptr()) == ash::ext::subgroup_size_control::NAME) {
            return false;
        }
        let mut control = vk::PhysicalDeviceSubgroupSizeControlFeatures::default();
        instance.get_physical_device_features2(physical, &mut vk::PhysicalDeviceFeatures2::default().push_next(&mut control));
        let mut sizes = vk::PhysicalDeviceSubgroupSizeControlProperties::default();
        instance.get_physical_device_properties2(physical, &mut vk::PhysicalDeviceProperties2::default().push_next(&mut sizes));
        control.subgroup_size_control == vk::TRUE
            && sizes.required_subgroup_size_stages.contains(vk::ShaderStageFlags::COMPUTE)
            && (sizes.min_subgroup_size..=sizes.max_subgroup_size).contains(&SUBGROUP)
    }

    /// The objects every run uses. A failure here is out of memory: the caller destroys the device.
    #[allow(clippy::type_complexity)]
    unsafe fn objects(
        device: &ash::Device,
        family: u32,
    ) -> Res<(vk::CommandPool, vk::CommandBuffer, vk::Fence, vk::DescriptorSetLayout, vk::PipelineLayout, vk::DescriptorPool, vk::DescriptorSet)> {
        let e = vk_err("cannot set up the device");
        let pool_info =
            vk::CommandPoolCreateInfo::default().queue_family_index(family).flags(vk::CommandPoolCreateFlags::RESET_COMMAND_BUFFER);
        let pool = device.create_command_pool(&pool_info, None).map_err(&e)?;
        let commands = device
            .allocate_command_buffers(&vk::CommandBufferAllocateInfo::default().command_pool(pool).command_buffer_count(1))
            .map_err(&e)?[0];
        let fence = device.create_fence(&vk::FenceCreateInfo::default(), None).map_err(&e)?;
        let bindings = [vk::DescriptorSetLayoutBinding::default()
            .binding(0)
            .descriptor_type(vk::DescriptorType::STORAGE_BUFFER)
            .descriptor_count(1)
            .stage_flags(vk::ShaderStageFlags::COMPUTE)];
        let set_layout =
            device.create_descriptor_set_layout(&vk::DescriptorSetLayoutCreateInfo::default().bindings(&bindings), None).map_err(&e)?;
        let push = [vk::PushConstantRange::default().stage_flags(vk::ShaderStageFlags::COMPUTE).size(PUSH_BYTES as u32)];
        let layouts = [set_layout];
        let layout = device
            .create_pipeline_layout(&vk::PipelineLayoutCreateInfo::default().set_layouts(&layouts).push_constant_ranges(&push), None)
            .map_err(&e)?;
        let sizes = [vk::DescriptorPoolSize::default().ty(vk::DescriptorType::STORAGE_BUFFER).descriptor_count(1)];
        let descriptors = device
            .create_descriptor_pool(&vk::DescriptorPoolCreateInfo::default().max_sets(1).pool_sizes(&sizes), None)
            .map_err(&e)?;
        let set = device
            .allocate_descriptor_sets(&vk::DescriptorSetAllocateInfo::default().descriptor_pool(descriptors).set_layouts(&layouts))
            .map_err(&e)?[0];
        Ok((pool, commands, fence, set_layout, layout, descriptors, set))
    }

    /// A compute pipeline from SPIR-V whose entry point is `main`.
    pub fn pipeline(&self, spirv: &[u32]) -> Res<vk::Pipeline> {
        // SAFETY: the SPIR-V comes from naga, which validated its source
        unsafe {
            let module = self
                .device
                .create_shader_module(&vk::ShaderModuleCreateInfo::default().code(spirv), None)
                .map_err(vk_err("the driver refused the shader"))?;
            let mut size = vk::PipelineShaderStageRequiredSubgroupSizeCreateInfo::default().required_subgroup_size(SUBGROUP);
            let mut stage = vk::PipelineShaderStageCreateInfo::default().stage(vk::ShaderStageFlags::COMPUTE).module(module).name(c"main");
            if self.subgroups {
                stage = stage.push_next(&mut size);
            }
            let info = [vk::ComputePipelineCreateInfo::default().stage(stage).layout(self.layout)];
            let made = self.device.create_compute_pipelines(vk::PipelineCache::null(), &info, None);
            self.device.destroy_shader_module(module, None);
            Ok(made.map_err(|(_, e)| format!("cannot build the shader: {e}"))?[0])
        }
    }

    pub fn destroy_pipeline(&self, pipeline: vk::Pipeline) {
        if self.lost.get() {
            return;
        }
        // SAFETY: every submission is waited for, so the pipeline is not in use
        unsafe { self.device.destroy_pipeline(pipeline, None) }
    }

    fn allocate(&self, bytes: u64, usage: vk::BufferUsageFlags, wanted: &[vk::MemoryPropertyFlags]) -> Res<Buffer> {
        // SAFETY: the buffer is bound to memory of its own size and type, and freed on failure
        unsafe {
            let buffer = self
                .device
                .create_buffer(&vk::BufferCreateInfo::default().size(bytes).usage(usage), None)
                .map_err(vk_err("cannot make a buffer"))?;
            let mut b = Buffer { buffer, memory: vk::DeviceMemory::null(), mapped: std::ptr::null_mut() };
            let needs = self.device.get_buffer_memory_requirements(buffer);
            let types = &self.memory.memory_types[..self.memory.memory_type_count as usize];
            let found = wanted.iter().find_map(|&flags| {
                let i = types.iter().enumerate().position(|(i, t)| needs.memory_type_bits & (1 << i) != 0 && t.property_flags.contains(flags))?;
                Some((i as u32, flags))
            });
            let made = match found {
                None => Err("no memory of the kind a buffer needs".to_string()),
                Some((index, flags)) => (|| {
                    let info = vk::MemoryAllocateInfo::default().allocation_size(needs.size).memory_type_index(index);
                    b.memory = self.device.allocate_memory(&info, None).map_err(vk_err("out of GPU memory"))?;
                    self.device.bind_buffer_memory(buffer, b.memory, 0).map_err(vk_err("cannot bind GPU memory"))?;
                    if flags.contains(vk::MemoryPropertyFlags::HOST_VISIBLE) {
                        let at = self.device.map_memory(b.memory, 0, vk::WHOLE_SIZE, vk::MemoryMapFlags::empty());
                        b.mapped = at.map_err(vk_err("cannot map GPU memory"))? as *mut f32;
                    }
                    Ok(())
                })(),
            };
            match made {
                Ok(()) => Ok(b),
                Err(e) => {
                    self.free(b);
                    Err(e)
                }
            }
        }
    }

    fn free(&self, b: Buffer) {
        if self.lost.get() {
            return;
        }
        // SAFETY: every submission is waited for, so the buffer is not in use
        unsafe {
            self.device.destroy_buffer(b.buffer, None);
            self.device.free_memory(b.memory, None);
        }
    }

    /// Run `steps` steps of the pipeline over `state` in place, in `workgroups` workgroups. `push`
    /// gives the push constants of the steps [first, first + count). When the device's pace shows
    /// that they will not end in `seconds` of its time, only as many workgroups go on as will.
    /// Returns how many, from the first, ended; 0, with `state` as it was, when none can or when
    /// `stop`, asked between submissions, answered true.
    #[allow(clippy::too_many_arguments)]
    pub fn run(
        &self,
        pipeline: vk::Pipeline,
        state: &mut [f32],
        workgroups: u32,
        steps: u32,
        seconds: f64,
        push: &dyn Fn(u32, u32) -> [u8; PUSH_BYTES],
        stop: &dyn Fn() -> bool,
    ) -> Res<u32> {
        if self.lost.get() {
            return Err("the GPU was lost".into());
        }
        use vk::{BufferUsageFlags as U, MemoryPropertyFlags as F};
        let bytes = std::mem::size_of_val(state) as u64;
        let host = F::HOST_VISIBLE | F::HOST_COHERENT;
        let staging = self.allocate(bytes, U::TRANSFER_SRC | U::TRANSFER_DST, &[host | F::HOST_CACHED, host])?;
        let local = match self.allocate(bytes, U::STORAGE_BUFFER | U::TRANSFER_SRC | U::TRANSFER_DST, &[F::DEVICE_LOCAL, F::empty()]) {
            Ok(b) => b,
            Err(e) => {
                self.free(staging);
                return Err(e);
            }
        };
        let ended = self.run_with(pipeline, state, &staging, &local, workgroups, steps, seconds, push, stop);
        self.free(staging);
        self.free(local);
        ended
    }

    #[allow(clippy::too_many_arguments)]
    fn run_with(
        &self,
        pipeline: vk::Pipeline,
        state: &mut [f32],
        staging: &Buffer,
        local: &Buffer,
        mut workgroups: u32,
        steps: u32,
        seconds: f64,
        push: &dyn Fn(u32, u32) -> [u8; PUSH_BYTES],
        stop: &dyn Fn() -> bool,
    ) -> Res<u32> {
        let d = &self.device;
        let whole = [vk::BufferCopy::default().size(std::mem::size_of_val(state) as u64)];
        // SAFETY: the staging memory is mapped, coherent and as long as `state`; every submission
        // is waited for before the host touches it again
        unsafe {
            std::ptr::copy_nonoverlapping(state.as_ptr(), staging.mapped, state.len());
            let info = [vk::DescriptorBufferInfo::default().buffer(local.buffer).range(vk::WHOLE_SIZE)];
            let write = vk::WriteDescriptorSet::default()
                .dst_set(self.set)
                .descriptor_type(vk::DescriptorType::STORAGE_BUFFER)
                .buffer_info(&info);
            d.update_descriptor_sets(&[write], &[]);
            self.submit(&|c| d.cmd_copy_buffer(c, staging.buffer, local.buffer, &whole))?;
            let mut first = 0;
            let mut count = 16.min(steps);
            let mut spent = 0.0;
            // steps and seconds since the workgroups last became fewer: their pace
            let mut pace = (0u32, 0.0f64);
            while first < steps {
                if stop() {
                    return Ok(0);
                }
                let constants = push(first, count);
                let t = Instant::now();
                self.submit(&|c| {
                    d.cmd_bind_pipeline(c, vk::PipelineBindPoint::COMPUTE, pipeline);
                    d.cmd_bind_descriptor_sets(c, vk::PipelineBindPoint::COMPUTE, self.layout, 0, &[self.set], &[]);
                    d.cmd_push_constants(c, self.layout, vk::ShaderStageFlags::COMPUTE, 0, &constants);
                    d.cmd_dispatch(c, workgroups, 1, 1);
                })?;
                first += count;
                let took = t.elapsed().as_secs_f64().max(1e-6);
                spent += took;
                pace = (pace.0 + count, pace.1 + took);
                if pace.1 >= PACE_SECONDS {
                    let fit = fitting(workgroups, pace.1 / pace.0 as f64 * (steps - first) as f64, seconds - spent, OVERRUN * seconds);
                    if fit == 0 {
                        return Ok(0);
                    }
                    if fit < workgroups {
                        (workgroups, pace) = (fit, (0, 0.0));
                    }
                }
                // at most four times as many steps as the last submission, whose time may be noise
                count = ((count as f64 * (SUBMISSION_SECONDS / took).min(4.0)) as u32).max(1).min((steps - first).max(1));
            }
            self.submit(&|c| d.cmd_copy_buffer(c, local.buffer, staging.buffer, &whole))?;
            std::ptr::copy_nonoverlapping(staging.mapped, state.as_mut_ptr(), state.len());
        }
        Ok(workgroups)
    }

    /// Record, submit and wait. Everything earlier submissions wrote is visible to this one, and
    /// what it writes to the host.
    unsafe fn submit(&self, record: &dyn Fn(vk::CommandBuffer)) -> Res<()> {
        let e = vk_err("the GPU failed");
        let d = &self.device;
        let c = self.commands;
        d.begin_command_buffer(c, &vk::CommandBufferBeginInfo::default().flags(vk::CommandBufferUsageFlags::ONE_TIME_SUBMIT)).map_err(&e)?;
        let work = vk::PipelineStageFlags::COMPUTE_SHADER | vk::PipelineStageFlags::TRANSFER;
        let barrier = |to_stage, to| {
            let all = [vk::MemoryBarrier::default().src_access_mask(vk::AccessFlags::MEMORY_WRITE).dst_access_mask(to)];
            d.cmd_pipeline_barrier(c, work, to_stage, vk::DependencyFlags::empty(), &all, &[], &[]);
        };
        barrier(work, vk::AccessFlags::MEMORY_READ | vk::AccessFlags::MEMORY_WRITE);
        record(c);
        barrier(vk::PipelineStageFlags::HOST, vk::AccessFlags::HOST_READ);
        d.end_command_buffer(c).map_err(&e)?;
        d.reset_fences(&[self.fence]).map_err(&e)?;
        let commands = [c];
        let submitted = d.queue_submit(self.queue, &[vk::SubmitInfo::default().command_buffers(&commands)], self.fence);
        submitted.and_then(|()| d.wait_for_fences(&[self.fence], true, FENCE_TIMEOUT)).map_err(|why| {
            // whatever went wrong, the submission may still run
            self.lost.set(true);
            format!("{}; it is not used again until a restart", e(why))
        })
    }
}

/// How many of `workgroups` can go on when all of them need `needed` more seconds and `left` are;
/// all when they end at most `over` late.
fn fitting(workgroups: u32, needed: f64, left: f64, over: f64) -> u32 {
    if needed <= (left + over).max(0.0) {
        return workgroups;
    }
    // a pace is measured over a moment in which another program may have had the GPU: a cut goes no
    // further than to a quarter, and the next one follows a new measurement
    let fit = (workgroups as f64 * left.max(0.0) / needed) as u32;
    if left > 0.0 { fit.max(workgroups / 4) } else { fit }
}

/// Bytes of push constants a shader takes (Vulkan guarantees 128).
pub const PUSH_BYTES: usize = 36;

pub fn push_words(words: &[u32; PUSH_BYTES / 4]) -> [u8; PUSH_BYTES] {
    let mut out = [0u8; PUSH_BYTES];
    for (to, w) in out.chunks_exact_mut(4).zip(words) {
        to.copy_from_slice(&w.to_ne_bytes());
    }
    out
}

struct Opened {
    device: ash::Device,
    memory: vk::PhysicalDeviceMemoryProperties,
    queue: vk::Queue,
    pool: vk::CommandPool,
    commands: vk::CommandBuffer,
    fence: vk::Fence,
    set_layout: vk::DescriptorSetLayout,
    layout: vk::PipelineLayout,
    descriptors: vk::DescriptorPool,
    set: vk::DescriptorSet,
    subgroups: bool,
    name: String,
    limits: Limits,
}

impl Drop for Device {
    fn drop(&mut self) {
        if self.lost.get() {
            return;
        }
        // SAFETY: the queue is idle, and children go before the device and the instance
        unsafe {
            let _ = self.device.device_wait_idle();
            self.device.destroy_descriptor_pool(self.descriptors, None);
            self.device.destroy_pipeline_layout(self.layout, None);
            self.device.destroy_descriptor_set_layout(self.set_layout, None);
            self.device.destroy_fence(self.fence, None);
            self.device.destroy_command_pool(self.pool, None);
            self.device.destroy_device(None);
            self.instance.destroy_instance(None);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::fitting;

    #[test]
    fn a_batch_shrinks_to_its_time_and_a_finished_one_stays() {
        assert_eq!(fitting(64, 1.0, 2.0, 0.0), 64);
        assert_eq!(fitting(64, 4.0, 1.0, 0.0), 16);
        assert_eq!(fitting(64, 100.0, 1.0, 0.0), 16);
        assert_eq!(fitting(1, 100.0, 1.0, 0.0), 0);
        assert_eq!(fitting(64, 1.0, -0.1, 0.0), 0);
        // no step is left: late or not, every run has ended
        assert_eq!(fitting(64, 0.0, -0.1, 0.0), 64);
        assert_eq!(fitting(64, 1.0, f64::INFINITY, 0.0), 64);
        // nearly done, a little late
        assert_eq!((fitting(2, 0.1, -0.5, 1.0), fitting(2, 0.6, -0.5, 1.0)), (2, 0));
    }
}
