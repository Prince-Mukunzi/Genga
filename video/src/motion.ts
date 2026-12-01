import {Easing, interpolate, spring} from 'remotion';

export const ramp = (frame: number, from: number, to: number, easing = Easing.bezier(0.22, 1, 0.36, 1)) =>
  interpolate(frame, [from, to], [0, 1], {easing, extrapolateLeft: 'clamp', extrapolateRight: 'clamp'});

export const pop = (frame: number, at: number, damping = 13, stiffness = 130) =>
  spring({frame: frame - at, fps: 60, config: {damping, stiffness, mass: 0.8}});

export const mix = (a: number, b: number, t: number) => a + (b - a) * t;
