//! The hardening shader for one problem: harden.wgsl behind the problem's constants, as SPIR-V.

use crate::vk::Limits;
use naga::back::spv;
use naga::valid::{Capabilities, ValidationFlags, Validator};
use polypack_flat::shapes::{bounding_radius, circumradius, inradius, piece_inradius, Problem, DISK_RADIUS};
use polypack_flat::methods::harden;

pub const SOURCE: &str = include_str!("harden.wgsl");

/// Invocations a workgroup is filled up to with replicas of a small problem.
const GROUP: usize = 128;
/// Most neighbours a piece keeps when the workgroup's memory allows: more than fit around a piece
/// within reach unless pieces lie on top of each other, as they may for a few steps of a start.
const NEIGHBOURS: usize = 32;
const FEWEST_NEIGHBOURS: usize = 12;

/// How a problem's replicas are laid out in workgroups.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Shape {
    /// Replicas per workgroup.
    pub replicas: usize,
    /// Most neighbours a piece keeps.
    pub neighbours: usize,
}

/// The layout for `p` pieces, or None when a replica does not fit a workgroup of this device.
pub fn layout(p: usize, limits: &Limits) -> Option<Shape> {
    let most = limits.invocations as usize;
    if p == 0 || p > most {
        return None;
    }
    // the count of replicas that leaves the fewest lanes of its subgroups empty
    let waste = |g: usize| (g * p).next_multiple_of(crate::vk::SUBGROUP as usize) as f64 / (g * p) as f64;
    let fits = (1..=GROUP.min(most) / p).min_by(|&a, &b| waste(a).total_cmp(&waste(b)));
    let replicas = fits.unwrap_or(1);
    let pieces = replicas * p;
    // two poses of 16 bytes per piece and twelve counters per replica (torus.wgsl; the plane has six); two neighbours to a word
    let left = (limits.workgroup_memory as usize).checked_sub(32 * pieces + 48 * replicas)?;
    let neighbours = (left / (2 * pieces)).min(NEIGHBOURS) & !1;
    (neighbours >= FEWEST_NEIGHBOURS).then_some(Shape { replicas, neighbours })
}

/// A problem's constants, which come before harden.wgsl.
pub fn constants(problem: &Problem, rigid: bool, shape: Shape) -> String {
    let n = problem.n;
    let (r1, i1) = if n == 0 { (0.0, DISK_RADIUS) } else { (circumradius(n), inradius(n)) };
    let mut s = format!(
        "const N = {n}u;\nconst M = {}u;\nconst P = {}u;\nconst G = {}u;\nconst K = {}u;\nconst RIGID = {rigid};\n",
        problem.m, problem.p, shape.replicas, shape.neighbours
    );
    for (name, v) in [
        ("R1", r1),
        ("I1", i1),
        ("APOTHEM", polypack_flat::shapes::container_inradius(problem.m)),
        ("UNIT", harden::size_unit(problem.m)),
        ("CAP", harden::translation_cap(n)),
        ("LENGTH", 2.0 * piece_inradius(n)),
        // [CALC] the fastest of those tried on an RX 6800, over P = 11 to 500
        ("SKIN", 0.15 * bounding_radius(n)),
        ("SKIN_NOISE", 25.0),
        ("SKIN_MOST", 1.5 * bounding_radius(n)),
    ] {
        s.push_str(&format!("const {name}: f32 = {:?};\n", v as f32));
    }
    s
}

/// Validated SPIR-V of a WGSL text with one entry point, `main`.
pub fn compile(wgsl: &str) -> Result<Vec<u32>, String> {
    let module = naga::front::wgsl::parse_str(wgsl).map_err(|e| e.emit_to_string(wgsl))?;
    let info = Validator::new(ValidationFlags::all(), Capabilities::IMMEDIATES)
        .validate(&module)
        .map_err(|e| e.emit_to_string(wgsl))?;
    // every index of the shader is in range by its loops: no clamping
    let options = spv::Options { lang_version: (1, 3), bounds_check_policies: Default::default(), zero_initialize_workgroup_memory: spv::ZeroInitializeWorkgroupMemoryMode::None, ..Default::default() };
    let pipeline = spv::PipelineOptions { shader_stage: naga::ShaderStage::Compute, entry_point: "main".into() };
    spv::write_vec(&module, &info, &options, Some(&pipeline)).map_err(|e| e.to_string())
}
