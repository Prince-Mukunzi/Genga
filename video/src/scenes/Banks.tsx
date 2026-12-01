import {Easing, useCurrentFrame} from 'remotion';
import {AppCard} from '../AppCard';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Scrim, Stage} from '../Stage';

const cards = ['momo-242200', 'bk', 'equity', 'airtel', 'im', 'access', 'ncba', 'cash'];

const first = 8;
const gap = 15;
const spread = 135;
const hero = 960;
const small = 496;

export const Banks = () => {
  const frame = useCurrentFrame();
  const grid = ramp(frame, spread - 6, spread + 24, Easing.bezier(0.65, 0, 0.2, 1));
  const drift = ramp(frame, spread, 240, Easing.linear);

  return (
    <Stage length={240} hits={[spread + 14]} glow="255,204,0">
      <div style={{position: 'absolute', inset: 0, perspective: 2200}}>
        <div style={{position: 'absolute', inset: 0, transformOrigin: '540px 1100px', transform: `rotateX(${grid * mix(9, 2, drift)}deg) rotateY(${grid * mix(-9, 6, drift)}deg) scale(${1 + grid * drift * 0.04})`}}>
          {cards.map((name, i) => {
            const at = first + i * gap;
            if (frame < at) return null;
            const enter = pop(frame, at, 15, 150);
            // How many newer cards have landed on top of this one.
            const buried = cards.slice(i + 1).reduce((sum, _, j) => sum + ramp(frame, at + (j + 1) * gap, at + (j + 1) * gap + 14), 0);
            const stackX = 540;
            const stackY = 1180 - buried * 92 + (1 - enter) * 900;
            const gridX = 540 + (i % 2 === 0 ? -1 : 1) * (small / 2 + 9);
            const gridY = 650 + Math.floor(i / 2) * 285 + (i % 2) * 90;
            const width = mix(hero * (1 - buried * 0.05), small, grid);
            return (
              <div
                key={name}
                style={{
                  position: 'absolute',
                  left: mix(stackX, gridX, grid),
                  top: mix(stackY, gridY, grid),
                  transform: `translate(-50%, -50%) rotateX(${(1 - enter) * 55}deg)`,
                  filter: `brightness(${mix(Math.max(0.45, 1 - buried * 0.09), 1, grid)})`,
                }}
              >
                <AppCard name={name} width={width} sheen={ramp(frame, grid > 0 ? spread + 28 + i * 4 : at + 2, grid > 0 ? spread + 58 + i * 4 : at + 30)} />
              </div>
            );
          })}
        </div>
      </div>
      <Scrim />
      <Headline frame={frame} lines={['MOMO, BANKS', 'AND CASH']} from={4} to={999} top={48} size={128} />
    </Stage>
  );
};
