import {Img, Easing, staticFile, useCurrentFrame} from 'remotion';
import {Crop} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Scrim, Stage} from '../Stage';

// Tops of the stacked cards in the accounts capture.
const tops = [847, 1069, 1291, 1513, 1736, 1958, 2180, 2402];
const width = 940;
const scale = width / 1220;
const step = 138;
const gap = 13;

export const Banks = () => {
  const frame = useCurrentFrame();
  const fan = ramp(frame, 150, 190, Easing.inOut(Easing.cubic)) * (1 - ramp(frame, 205, 228, Easing.inOut(Easing.cubic)));
  const sway = ramp(frame, 0, 240, Easing.linear);

  return (
    <Stage length={240} hits={[gap * 8 + 12]} glow="255,204,0">
      <div style={{position: 'absolute', inset: 0, perspective: 2000}}>
        <div style={{position: 'absolute', inset: 0, transformOrigin: '540px 1150px', transform: `rotateY(${mix(-18, 12, sway)}deg) rotateX(${mix(16, 4, sway)}deg) scale(${1 - fan * 0.04})`}}>
          {[...tops, -1].map((top, i) => {
            const t = pop(frame, 6 + i * gap, 13, 150);
            const side = i % 2 === 0 ? -1 : 1;
            return (
              <div
                key={i}
                style={{
                  position: 'absolute',
                  left: 540 - width / 2 + side * ((1 - t) * 1100 + fan * 55),
                  top: 405 + i * step,
                  opacity: Math.min(1, t * 2),
                  transform: `rotate(${side * ((1 - t) * 22 + fan * 3.5)}deg)`,
                  borderRadius: 72 * scale,
                  overflow: 'hidden',
                  boxShadow: '0 -8px 30px rgba(0,0,0,0.45)',
                }}
              >
                {top < 0 ? (
                  <Img src={staticFile('credit-card.png')} style={{display: 'block', width}} />
                ) : (
                  <Crop name="accounts" x={50} y={top} w={1220} h={222} scale={scale} />
                )}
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
