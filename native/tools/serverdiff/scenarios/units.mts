// Which space problems the unit change of 2026-10-27 touches: those with disk or ball pieces or a
// circle or ball container. The scenarios use it to pick problems that the units gate answers
// differently from the others. This is the same decision as `spaceAffected` of the server
// (the Rust server's units_gate.rs, `space_affected`), written out here so that the scenario
// generators do not depend on any server's code.
import { SpaceName, isSpaceName, parseSpaceId } from "@polypack/spaces";

export function spaceAffected(space: string, id: string): boolean {
  if (!isSpaceName(space)) return false;
  const parsed = parseSpaceId(space as SpaceName, id);
  if (typeof parsed === "string") return false;
  const f = parsed.fields as Record<string, string | number>;
  switch (space) {
    // disks (N = 0) on a surface, a sphere or a torus
    case "surface":
    case "sphere":
    case "torus":
      return f.N === 0;
    case "boundary":
      return f.piece === "ball";
    // balls as pieces or a ball as the container
    case "balls":
      return f.piece === "ball" || f.container === "ball";
    // flat disks (or, at K != 0, archived ones) and curved polygons in a disk
    case "curved":
      return f.N === 0 || f.M === 0;
    default:
      return false;
  }
}
