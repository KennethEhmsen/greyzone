//! Rust side of Grey Zone, loaded by Godot through godot-rust (gdext).
//!
//! Build with `cargo build` (debug) or `cargo build --release` from this
//! folder. Godot picks the library up through `greyzone.gdextension` in the
//! project root. If the library isn't built, the game falls back to the
//! GDScript version in `scripts/ballistics.gd`.

use godot::prelude::*;

pub mod ballistics;

struct GreyZoneExtension;

#[gdextension]
unsafe impl ExtensionLibrary for GreyZoneExtension {}

/// Bullet ballistics exposed to GDScript as the `Ballistics` class.
#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct Ballistics {
    base: Base<RefCounted>,
}

#[godot_api]
impl Ballistics {
    /// Simulates a bullet with gravity and quadratic air drag and returns the
    /// points of its path, `step` seconds apart, until it has travelled
    /// `max_distance` metres. The caller raycasts between consecutive points.
    #[func]
    fn trajectory(
        &self,
        origin: Vector3,
        velocity: Vector3,
        drag: f32,
        gravity: f32,
        step: f32,
        max_distance: f32,
    ) -> PackedVector3Array {
        let params = ballistics::Params { drag, gravity, step, max_distance };
        ballistics::simulate([origin.x, origin.y, origin.z], [velocity.x, velocity.y, velocity.z], &params)
            .into_iter()
            .map(|[x, y, z]| Vector3::new(x, y, z))
            .collect()
    }
}
