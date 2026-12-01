import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {at, Device, Shot, Tilted} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Scrim, Stage} from '../Stage';
import {colors, font} from '../theme';

const keys = [
  {label: '4', x: 183, y: 1959},
  {label: '5', x: 502, y: 1959},
  {label: '0', x: 502, y: 2319},
  {label: '0', x: 502, y: 2319},
  {label: '+', x: 1135, y: 2322},
  {label: '1', x: 183, y: 1780},
  {label: '2', x: 502, y: 1780},
  {label: '0', x: 502, y: 2319},
  {label: '0', x: 502, y: 2319},
];

const first = 15;
const gap = 15;
const total = 150;

export const Keypad = () => {
  const frame = useCurrentFrame();
  const arrive = pop(frame, 0, 15, 90);
  const typed = Math.max(0, Math.min(keys.length, Math.floor((frame - first) / gap) + 1));
  const sum = pop(frame, total, 10, 130);
  const amount = at(660, 810);

  return (
    <Stage length={180} hits={[total]} glow="255,69,58">
      <AbsoluteFill style={{opacity: 1 - Math.min(1, sum) * 0.8, filter: sum > 0.01 ? `blur(${Math.min(1, sum) * 9}px)` : 'none'}}>
        <Tilted y={mix(-24, 0, arrive)} x={mix(12, 0, arrive)} dy={(1 - arrive) * 400} scale={1 + ramp(frame, first, total, Easing.linear) * 0.08} origin="540px 1500px">
          <Device>
            <Shot name={`key${typed}`} />
          </Device>
        </Tilted>
      </AbsoluteFill>

      {keys.map((key, i) => {
        const start = first + i * gap;
        const t = ramp(frame, start, start + 30, Easing.out(Easing.cubic));
        if (frame < start || t >= 1) return null;
        const from = at(key.x, key.y);
        const side = i % 2 === 0 ? -1 : 1;
        return (
          <div
            key={start}
            style={{
              position: 'absolute',
              left: mix(from.x, 540 + side * 300, t),
              top: mix(from.y, 760 - (i % 3) * 90, t),
              width: 190,
              height: 190,
              borderRadius: 60,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              fontFamily: font,
              fontSize: 120,
              fontWeight: 700,
              background: colors.offWhite,
              color: '#17171A',
              boxShadow: '0 30px 80px rgba(0,0,0,0.7)',
              opacity: 1 - ramp(frame, start + 16, start + 30),
              transform: `translate(-50%, -50%) scale(${0.6 + t * 1.1}) rotate(${side * t * 24}deg)`,
            }}
          >
            {key.label}
          </div>
        );
      })}

      {frame >= total ? (
        <div style={{position: 'absolute', left: 0, right: 0, top: mix(amount.y, 960, sum), textAlign: 'center', fontFamily: font, transform: `translateY(-50%) scale(${mix(0.5, 1, sum)})`}}>
          <div style={{fontSize: 340, fontWeight: 800, letterSpacing: -14, color: colors.offWhite, textShadow: '0 30px 100px black, 0 0 90px rgba(255,69,58,0.55)'}}>5,700</div>
          <div style={{fontSize: 74, fontWeight: 600, color: colors.muted}}>4500 + 1200</div>
        </div>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['JUST', 'TYPE IT']} from={4} to={total - 4} top={48} size={128} />
      <Headline frame={frame} lines={['IT DOES', 'THE MATH']} from={total + 2} to={999} top={48} size={128} />
    </Stage>
  );
};
