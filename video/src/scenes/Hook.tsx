import {AbsoluteFill, Easing, Img, random, staticFile, useCurrentFrame} from 'remotion';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Notification, purchase, transfer} from '../Notification';
import {colors, font} from '../theme';

const messages = [
  transfer('4500', 'Aline UWASE', '250788000111', '07:12:09', 100, 412300),
  purchase('1200', 'DEMO MOTO LTD', '07:40:51', 411100, 1),
  transfer('28700', 'Diane DEMO', '250788000222', '08:05:33', 250, 382150),
  purchase('10000', 'DEMO POWER LTD', '08:31:02', 372150, 2),
  transfer('5000', 'Kevin SAMPLE', '250788000333', '08:47:19', 100, 367050),
  purchase('3000', 'DEMO CAFE LTD', '09:02:44', 364050, 3),
  transfer('65000', 'Claire SAMPLE', '250788000444', '09:15:27', 500, 298550),
  purchase('2000', 'MTN RWANDACELL  LIMITED', '09:21:08', 296550, 4),
  transfer('48000', 'Yves DEMO', '250788000555', '09:30:56', 250, 248300),
  purchase('2400', 'DEMO PHARMACY', '09:38:34', 245900, 5),
];

const suck = 124;
const land = 150;

export const Hook = () => {
  const frame = useCurrentFrame();
  const pull = ramp(frame, suck, land, Easing.in(Easing.cubic));
  const logo = pop(frame, land - 2, 10, 140);
  const exit = ramp(frame, 168, 180, Easing.in(Easing.cubic));
  const dim = ramp(frame, 58, 76) * (1 - pull);

  return (
    <AbsoluteFill style={{background: colors.background, fontFamily: font, overflow: 'hidden'}}>
      {messages.map((body, i) => {
        // Arrivals bunch up toward the end so the pile feels like it is speeding up.
        const at = i === 0 ? -10 : Math.round((92 * Math.pow(i / messages.length, 0.62)) / 7.5) * 7.5;
        if (frame < at || pull >= 1) return null;
        const t = pop(frame, at, 13, 170);
        const x = 540 + (random(`x${i}`) - 0.5) * 100;
        const y = [760, 1180, 360, 1560, 960, 560, 1360, 220, 1700, 880][i] ?? 960;
        const tilt = i === 0 ? 0 : (random(`r${i}`) - 0.5) * 12;
        return (
          <div
            key={body}
            style={{
              position: 'absolute',
              left: mix(x, 540, pull) - 480,
              top: mix(y, 960, pull) - 150 - (1 - t) * 220,
              opacity: Math.min(1, t * 2),
              transform: `scale(${(1.12 - 0.12 * t) * (1 - pull)}) rotate(${tilt + pull * 240}deg)`,
            }}
          >
            <Notification body={body} />
          </div>
        );
      })}
      <AbsoluteFill style={{background: colors.background, opacity: dim * 0.72}} />
      <div style={{transform: `scale(${1 - pull})`, transformOrigin: '540px 960px', position: 'absolute', inset: 0, textShadow: '0 10px 60px black'}}>
        <Headline frame={frame} lines={['WHERE', 'DID IT', 'GO?']} from={60} to={999} top={640} size={230} />
      </div>
      {frame >= land - 2 ? (
        <AbsoluteFill style={{alignItems: 'center', justifyContent: 'center', transform: `scale(${1 + exit * 7})`, opacity: 1 - exit}}>
          <div
            style={{
              position: 'absolute',
              width: 300 + ramp(frame, land, land + 30) * 1500,
              height: 300 + ramp(frame, land, land + 30) * 1500,
              borderRadius: '50%',
              border: '6px solid rgba(237,234,228,0.7)',
              opacity: 1 - ramp(frame, land, land + 30),
            }}
          />
          <Img src={staticFile('logo.png')} style={{width: 420, transform: `scale(${logo}) rotate(${(1 - logo) * -200}deg)`, filter: 'drop-shadow(0 0 60px rgba(237,234,228,0.35))'}} />
        </AbsoluteFill>
      ) : null}
    </AbsoluteFill>
  );
};
