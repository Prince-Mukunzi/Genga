import {AbsoluteFill, useCurrentFrame} from 'remotion';
import {at, Crop, Device, Shot, Tilted} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Pop} from '../Pop';
import {Scrim, Stage} from '../Stage';

const rows = [0, 1, 2, 3, 4];
const top = 368;
const step = 216;
const height = 193;
const t = {lift: 60, back: 150};

export const Recurring = () => {
  const frame = useCurrentFrame();
  const arrive = pop(frame, 0, 15, 90);
  const lift = pop(frame, t.lift, 13, 100);
  const away = Math.min(1, lift) * (1 - ramp(frame, t.back, t.back + 18));

  return (
    <Stage length={180} hits={[t.lift]} glow="48,209,88">
      <AbsoluteFill style={{opacity: 1 - away * 0.84, filter: away > 0.01 ? `blur(${away * 10}px)` : 'none'}}>
        <Tilted y={mix(-26, -4, arrive)} x={mix(14, 3, arrive)} dy={(1 - arrive) * 500} scale={1 - away * 0.1}>
          <Device>
            <Shot name="recurring" />
          </Device>
        </Tilted>
      </AbsoluteFill>
      {frame >= t.lift
        ? rows.map((i) => {
            const each = pop(frame, t.lift + i * 7.5, 12, 130) * (1 - ramp(frame, t.back + i * 2, t.back + 18 + i * 2));
            const from = at(660, top + i * step + height / 2);
            const side = i % 2 === 0 ? -1 : 1;
            return each > 0.01 ? (
              <Pop key={i} x={mix(from.x, 540 + side * 22, each)} y={mix(from.y, 580 + i * 250, each)} scale={mix(1, 1.5, each)} turn={(1 - each) * side * 45} tilt={side * 2.5 * each} opacity={Math.min(1, each * 3)}>
                <div style={{borderRadius: 30, overflow: 'hidden', boxShadow: '0 30px 70px rgba(0,0,0,0.8), 0 0 0 1.5px rgba(255,255,255,0.16)'}}>
                  <Crop name="recurring" x={47} y={top + i * step} w={1224} h={height} scale={720 / 1320} />
                </div>
              </Pop>
            ) : null;
          })
        : null}
      <Scrim />
      <Headline frame={frame} lines={['BILLS ON', 'REPEAT']} from={4} to={t.lift - 4} top={48} size={128} />
      <Headline frame={frame} lines={['NEVER', 'A SURPRISE']} from={t.lift} to={999} top={48} size={128} />
    </Stage>
  );
};
