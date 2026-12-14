//! Engine-independent ballistics, so it can be unit tested with `cargo test`.

/// Simulation settings. `drag` is the quadratic drag factor k in a = -k|v|v (1/m).
pub struct Params {
    pub drag: f32,
    pub gravity: f32,
    pub step: f32,
    pub max_distance: f32,
}

const MAX_STEPS: usize = 10_000;

type V3 = [f32; 3];

fn len(v: V3) -> f32 {
    (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]).sqrt()
}

/// Semi-implicit Euler integration. Returns the path, starting at `origin`.
pub fn simulate(origin: V3, velocity: V3, p: &Params) -> Vec<V3> {
    let mut pos = origin;
    let mut vel = velocity;
    let mut travelled = 0.0;
    let mut points = vec![pos];
    if p.step <= 0.0 {
        return points;
    }
    while travelled < p.max_distance && points.len() < MAX_STEPS {
        let speed = len(vel);
        for (i, v) in vel.iter_mut().enumerate() {
            let gravity = if i == 1 { -p.gravity } else { 0.0 };
            *v += (gravity - p.drag * speed * *v) * p.step;
        }
        let next = [pos[0] + vel[0] * p.step, pos[1] + vel[1] * p.step, pos[2] + vel[2] * p.step];
        travelled += len([next[0] - pos[0], next[1] - pos[1], next[2] - pos[2]]);
        pos = next;
        points.push(pos);
    }
    points
}

#[cfg(test)]
mod tests {
    use super::*;

    const RIFLE: Params = Params { drag: 0.0011, gravity: 9.8, step: 1.0 / 240.0, max_distance: 400.0 };

    #[test]
    fn bullet_drops_and_slows() {
        let path = simulate([0.0, 0.0, 0.0], [0.0, 0.0, -880.0], &RIFLE);
        let last = *path.last().unwrap();
        assert!(last[2] <= -399.0, "travels the full distance");
        assert!(last[1] < -0.5 && last[1] > -3.0, "drops a plausible amount, got {}", last[1]);
        let first_step = path[0][2] - path[1][2];
        let last_step = path[path.len() - 2][2] - last[2];
        assert!(last_step < first_step, "drag slows the bullet");
    }

    #[test]
    fn no_drag_no_gravity_is_a_straight_line() {
        let p = Params { drag: 0.0, gravity: 0.0, step: 0.01, max_distance: 100.0 };
        let path = simulate([1.0, 2.0, 3.0], [100.0, 0.0, 0.0], &p);
        assert!(path.iter().all(|v| v[1] == 2.0 && v[2] == 3.0));
    }

    #[test]
    fn zero_step_returns_origin_only() {
        let p = Params { drag: 0.0, gravity: 9.8, step: 0.0, max_distance: 100.0 };
        assert_eq!(simulate([0.0; 3], [1.0, 0.0, 0.0], &p).len(), 1);
    }
}
