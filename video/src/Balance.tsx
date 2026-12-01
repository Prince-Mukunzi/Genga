import {Easing} from 'remotion';
import {pop, ramp} from './motion';
import {beat, colors, font} from './theme';

const total = 'R₣2,146,300';
const size = 156;
const line = size * 1.15;

export const Balance = ({frame}: {frame: number}) => {
  const enter = pop(frame, beat.roll - 4, 12, 150);
  const leave = ramp(frame, beat.fall - 4, beat.fall + 14, Easing.in(Easing.cubic));
  if (frame < beat.roll - 4 || leave >= 1) return null;

  let digit = 0;
  return (
    <div
      style={{
        position: 'absolute',
        inset: 0,
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        justifyContent: 'center',
        fontFamily: font,
        opacity: Math.min(1, enter * 2) * (1 - leave),
        transform: `scale(${(0.5 + 0.5 * enter) * (1 - leave * 0.6) + ramp(frame, beat.roll, beat.fall, Easing.linear) * 0.06})`,
      }}
    >
      <div style={{fontSize: 50, fontWeight: 600, color: colors.muted}}>All accounts</div>
      <div style={{display: 'flex', fontSize: size, fontWeight: 700, letterSpacing: -4, color: colors.offWhite, fontVariantNumeric: 'tabular-nums', textShadow: '0 12px 60px rgba(0,0,0,0.9)'}}>
        {[...total].map((char, i) => {
          if (!/\d/.test(char)) return <span key={i} style={{height: line, lineHeight: `${line}px`}}>{char}</span>;
          const order = digit++;
          const t = ramp(frame, beat.roll, beat.roll + 30 + order * 5, Easing.out(Easing.cubic));
          const steps = (10 * (2 + (order % 2)) + Number(char)) * t;
          return (
            <span key={i} style={{display: 'block', height: line, overflow: 'hidden', maskImage: t < 1 ? 'linear-gradient(transparent, black 22%, black 78%, transparent)' : 'none'}}>
              <span style={{display: 'block', transform: `translateY(${-(steps % 10) * line}px)`}}>
                {Array.from({length: 11}, (_, n) => (
                  <span key={n} style={{display: 'block', height: line, lineHeight: `${line}px`}}>{n % 10}</span>
                ))}
              </span>
            </span>
          );
        })}
      </div>
    </div>
  );
};
