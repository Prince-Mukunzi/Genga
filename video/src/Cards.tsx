import {Easing, Img, staticFile} from 'remotion';
import {mix, pop, ramp} from './motion';
import {beat, card, screen} from './theme';
import {slots} from './Phone';

type Pose = {x: number; y: number; scale: number; rx: number; ry: number; rz: number; blur: number};

type Spec = {name: string; slot: number; fan: Pose; orbit: Pose; glow: string; delay: number};

const specs: Spec[] = [
  {
    name: 'momo', slot: 0, delay: 0, glow: '#FFC800',
    fan: {x: 505, y: 585, scale: 1.5, rx: 10, ry: 18, rz: -9, blur: 0},
    orbit: {x: 430, y: 455, scale: 1.12, rx: 18, ry: 22, rz: -13, blur: 0},
  },
  {
    name: 'bk', slot: 1, delay: 5, glow: '#0F66D6',
    fan: {x: 590, y: 1050, scale: 1.55, rx: 6, ry: -20, rz: 6, blur: 0},
    orbit: {x: 650, y: 1500, scale: 1.25, rx: -16, ry: -22, rz: 9, blur: 0},
  },
  {
    name: 'equity', slot: 2, delay: 10, glow: '#A32A29',
    fan: {x: 500, y: 1510, scale: 1.48, rx: -10, ry: 16, rz: -6, blur: 0},
    orbit: {x: 240, y: 1745, scale: 0.9, rx: -10, ry: 30, rz: -18, blur: 7},
  },
];

const home = (slot: number): Pose => ({
  x: screen.left + (card.left + card.width / 2) * screen.scale,
  y: screen.top + ((slots[slot] ?? 0) + card.height / 2) * screen.scale,
  scale: 1,
  rx: 0,
  ry: 0,
  rz: 0,
  blur: 0,
});

const blend = (a: Pose, b: Pose, t: number): Pose => ({
  x: mix(a.x, b.x, t),
  y: mix(a.y, b.y, t),
  scale: mix(a.scale, b.scale, t),
  rx: mix(a.rx, b.rx, t),
  ry: mix(a.ry, b.ry, t),
  rz: mix(a.rz, b.rz, t),
  blur: Math.max(0, mix(a.blur, b.blur, t)),
});

const poseAt = (spec: Spec, frame: number) => {
  const out = pop(frame, beat.lift + spec.delay, 14, 110);
  const spread = ramp(frame, beat.roll - 8, beat.roll + 24);
  const back = ramp(frame, beat.fall + spec.delay, beat.land + spec.delay - 4, Easing.bezier(0.6, 0, 0.9, 0.6));
  const drift = Math.sin((frame + spec.delay * 9) / 26);

  const away = blend(blend(home(spec.slot), spec.fan, out), spec.orbit, spread);
  const floating = {...away, y: away.y + drift * 14 * out, rz: away.rz + drift * 1.2 * out};
  const spin = ramp(frame, beat.lift + spec.delay, beat.lift + spec.delay + 48) * 360;

  return {pose: blend(floating, home(spec.slot), back), spin, air: Math.min(1, out) * (1 - back)};
};

const width = card.width * screen.scale;
const height = card.height * screen.scale;
const radius = card.radius * screen.scale;

export const Cards = ({frame}: {frame: number}) => {
  if (frame < beat.lift) return null;
  return (
    <div style={{position: 'absolute', inset: 0, perspective: 1800}}>
      {specs.map((spec) => {
        const {pose, spin, air} = poseAt(spec, frame);
        const turn = (spec.slot % 2 === 0 ? spin : -spin) + pose.ry;
        const showsBack = Math.cos((turn * Math.PI) / 180) < 0;
        const sheen = ((frame * 2.2 + spec.delay * 20) % 260) - 80;
        return (
          <div
            key={spec.name}
            style={{
              position: 'absolute',
              left: pose.x - width / 2,
              top: pose.y - height / 2,
              width,
              height,
              borderRadius: radius,
              overflow: 'hidden',
              transform: `scale(${pose.scale}) rotateX(${pose.rx}deg) rotateY(${turn}deg) rotateZ(${pose.rz}deg)`,
              filter: pose.blur > 0.1 ? `blur(${pose.blur}px)` : 'none',
              boxShadow: `0 ${50 * air}px ${90 * air}px rgba(0,0,0,${0.55 * air}), 0 0 ${110 * air}px ${spec.glow}55`,
            }}
          >
            <Img
              src={staticFile(`card-${spec.name}.png`)}
              style={{width: '100%', height: '100%', transform: showsBack ? 'scaleX(-1)' : 'none', filter: showsBack ? 'brightness(0.55)' : 'none'}}
            />
            <div
              style={{
                position: 'absolute',
                inset: 0,
                opacity: air,
                background: `linear-gradient(105deg, transparent ${sheen}%, rgba(255,255,255,0.28) ${sheen + 14}%, transparent ${sheen + 30}%)`,
              }}
            />
          </div>
        );
      })}
    </div>
  );
};
