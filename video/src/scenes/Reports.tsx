import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {at, Device, Shot, Tilted} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Scrim, Stage} from '../Stage';
import {colors, font, screen} from '../theme';

// Measured from the capture shown 921px wide.
const k = 1320 / 921;
const centres = [84, 152, 221, 289, 357, 426, 494, 563, 631, 699, 768, 836];
const tops = [675, 653, 664, 626, 650, 603, 642, 618, 657, 635, 589, 912];
const base = 944;

const spend = [
  {name: 'Rent', share: 41, color: '#5AC8FA'},
  {name: 'Groceries', share: 22, color: '#30D158'},
  {name: 'Eating out', share: 12, color: '#64D2FF'},
  {name: 'Shopping', share: 9, color: '#AF52DE'},
  {name: 'Other', share: 16, color: '#55555C'},
];

const t = {lift: 75, back: 150};

export const Reports = () => {
  const frame = useCurrentFrame();
  const arrive = pop(frame, 0, 15, 80);
  const lift = pop(frame, t.lift, 13, 100);
  const close = ramp(frame, t.back, t.back + 18, Easing.in(Easing.cubic));
  const out = lift * (1 - close);
  const barY = at(660, 1950).y;

  return (
    <Stage length={180} hits={[t.lift]} glow="90,200,250">
      <AbsoluteFill style={{opacity: 1 - out * 0.85, filter: out > 0.01 ? `blur(${Math.min(1, out) * 10}px)` : 'none'}}>
        <Tilted y={mix(28, 5, arrive)} x={mix(14, 3, arrive)} dy={(1 - arrive) * 500} scale={1 - out * 0.1}>
          <Device>
            <Shot name="year-nobars" />
            {centres.map((centre, i) => {
              const grow = pop(frame, 14 + i * 3, 10, 150);
              const width = 19 * k * screen.scale;
              const full = (base - (tops[i] ?? base)) * k * screen.scale;
              const height = Math.max(width, full * grow);
              return (
                <div
                  key={centre + i}
                  style={{position: 'absolute', left: centre * k * screen.scale - width / 2, top: base * k * screen.scale - height, width, height, borderRadius: width, background: '#EDEAE4'}}
                />
              );
            })}
          </Device>
        </Tilted>
      </AbsoluteFill>

      {frame >= t.lift && out > 0.01 ? (
        <div style={{position: 'absolute', inset: 0, fontFamily: font}}>
          {spend.map((item, i) => {
            const each = pop(frame, t.lift + 8 + i * 6, 11, 140) * (1 - close);
            const width = 220 + item.share * 15;
            return (
              <div
                key={item.name}
                style={{
                  position: 'absolute',
                  left: 540 - width / 2 + Math.sin(i * 2.4) * 70 * each,
                  top: mix(barY, 520 + i * 232, each),
                  width,
                  height: mix(56, 190, each),
                  borderRadius: 52,
                  background: item.color,
                  opacity: Math.min(1, each * 2),
                  transform: `rotate(${Math.sin(i * 1.7) * 5 * each}deg)`,
                  boxShadow: '0 30px 70px rgba(0,0,0,0.6)',
                  display: 'flex',
                  flexDirection: 'column',
                  justifyContent: 'center',
                  alignItems: 'center',
                  color: item.name === 'Shopping' || item.name === 'Other' ? colors.offWhite : '#101014',
                  whiteSpace: 'nowrap',
                  overflow: 'hidden',
                }}
              >
                <div style={{fontSize: 72, fontWeight: 800, lineHeight: 1}}>{item.share}%</div>
                <div style={{fontSize: 38, fontWeight: 600}}>{item.name}</div>
              </div>
            );
          })}
        </div>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['SEE YOUR', 'YEAR']} from={4} to={t.lift - 6} top={48} size={128} />
      <Headline frame={frame} lines={['WHERE IT', 'WENT']} from={t.lift} to={999} top={48} size={128} />
    </Stage>
  );
};
