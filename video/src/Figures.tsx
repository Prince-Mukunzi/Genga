import {Easing} from 'remotion';
import {ramp} from './motion';
import {colors, font} from './theme';

/** A number whose changed digits turn over like a meter. */
export const RollingNumber = ({frame, from, to, at, size, color = colors.offWhite}: {frame: number; from: string; to: string; at: number; size: number; color?: string}) => {
  const line = size * 1.12;
  return (
    <div style={{display: 'flex', justifyContent: 'center', fontFamily: font, fontSize: size, fontWeight: 600, letterSpacing: -size * 0.025, color, fontVariantNumeric: 'tabular-nums', height: line, lineHeight: `${line}px`}}>
      {[...to].map((char, i) => {
        const old = from[i] ?? char;
        if (old === char) return <span key={i}>{char}</span>;
        const t = ramp(frame, at + i * 2, at + 22 + i * 2, Easing.bezier(0.7, 0, 0.15, 1));
        return (
          <span key={i} style={{display: 'block', height: line, overflow: 'hidden'}}>
            <span style={{display: 'block', transform: `translateY(${-t * line}px)`}}>
              <span style={{display: 'block'}}>{old}</span>
              <span style={{display: 'block'}}>{char}</span>
            </span>
          </span>
        );
      })}
    </div>
  );
};

export const Label = ({children, color = colors.muted, opacity = 1}: {children: string; color?: string; opacity?: number}) => (
  <div style={{fontFamily: font, fontSize: 40, fontWeight: 600, letterSpacing: 7, textTransform: 'uppercase', textAlign: 'center', color, opacity}}>{children}</div>
);
