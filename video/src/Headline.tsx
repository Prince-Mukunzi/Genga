import {pop, ramp} from './motion';
import {colors, font} from './theme';

type Props = {frame: number; lines: string[]; from: number; to: number; top: number; size: number};

export const Headline = ({frame, lines, from, to, top, size}: Props) => {
  const leave = ramp(frame, to - 12, to);
  if (frame < from || leave >= 1) return null;
  return (
    <div style={{position: 'absolute', top, width: '100%', textAlign: 'center', fontFamily: font, opacity: 1 - leave, transform: `translateY(${-leave * 60}px)`}}>
      {lines.map((text, i) => {
        const t = pop(frame, from + i * 7, 12, 170);
        return (
          <div key={text} style={{overflow: 'hidden', height: size * 1.05}}>
            <div style={{fontSize: size, lineHeight: 1.05, fontWeight: 800, letterSpacing: -size * 0.035, color: colors.offWhite, transform: `translateY(${(1 - t) * size * 1.1}px)`}}>
              {text}
            </div>
          </div>
        );
      })}
    </div>
  );
};
