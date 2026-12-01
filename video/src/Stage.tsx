import type {ReactNode} from 'react';
import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {ramp} from './motion';
import {colors} from './theme';

export const bump = (frame: number, at: number) => (frame < at ? 0 : Math.exp(-(frame - at) / 7));

type Props = {length: number; hits?: number[]; glow?: string; children: ReactNode};

/** Background, whip-in and whip-out, and a shake with a flash on every hit. */
export const Stage = ({length, hits = [], glow = '237,234,228', children}: Props) => {
  const frame = useCurrentFrame();
  const enter = ramp(frame, 0, 16);
  const leave = ramp(frame, length - 10, length, Easing.in(Easing.cubic));
  const punch = hits.reduce((sum, hit) => sum + bump(frame, hit), 0);
  const shake = punch * 14;

  return (
    <AbsoluteFill style={{background: colors.background, overflow: 'hidden'}}>
      <AbsoluteFill style={{background: `radial-gradient(circle at 50% ${42 + Math.sin(frame / 50) * 6}%, rgba(${glow},${0.14 + punch * 0.08}), transparent 55%)`}} />
      <AbsoluteFill
        style={{
          opacity: Math.min(1, enter * 1.6) * (1 - leave),
          filter: enter < 1 || leave > 0 ? `blur(${(1 - enter) * 14 + leave * 18}px)` : 'none',
          transform: `translate(${Math.sin(frame * 2.9) * shake}px, ${Math.cos(frame * 3.7) * shake + (1 - enter) * 380 - leave * 520}px) scale(${1 + (1 - enter) * 0.12})`,
        }}
      >
        {children}
      </AbsoluteFill>
      <AbsoluteFill style={{background: 'white', opacity: Math.min(0.35, punch * 0.22), mixBlendMode: 'overlay'}} />
    </AbsoluteFill>
  );
};

export const Scrim = () => (
  <AbsoluteFill style={{background: `linear-gradient(${colors.background} 9%, rgba(12,12,14,0.9) 15%, transparent 23%)`}} />
);
