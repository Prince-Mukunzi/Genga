import {AbsoluteFill, Easing, Img, random, staticFile, useCurrentFrame} from 'remotion';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {colors, font} from '../theme';

const payments = [
  ['Lunch', '4,500'], ['Moto', '1,200'], ['Groceries', '28,700'], ['Cash power', '10,000'],
  ['Data bundle', '5,000'], ['Coffee', '3,000'], ['Rent', '180,000'], ['Airtime', '2,000'],
  ['Pharmacy', '8,400'], ['Fuel', '15,000'], ['School fees', '65,000'], ['Dinner', '48,000'],
  ['Water', '6,200'], ['Salon', '7,000'], ['Cinema', '9,000'], ['Market', '12,300'],
] as const;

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
      {payments.map(([what, amount], i) => {
        // Arrivals bunch up toward the end so the pile feels like it is speeding up.
        const at = Math.round(92 * Math.pow(i / payments.length, 0.62)) - 10;
        if (frame < at || pull >= 1) return null;
        const t = pop(frame, at, 11, 190);
        const x = 540 + (random(`x${i}`) - 0.5) * 420;
        const y = i < 2 ? 640 + i * 560 : 260 + ((i * 397) % 1400);
        const tilt = (random(`r${i}`) - 0.5) * 22;
        return (
          <div
            key={what}
            style={{
              position: 'absolute',
              left: mix(x, 540, pull) - 390,
              top: mix(y, 960, pull) - 85,
              width: 780,
              padding: '34px 44px',
              boxSizing: 'border-box',
              borderRadius: 48,
              background: 'rgba(36,36,41,0.97)',
              border: '1.5px solid rgba(255,255,255,0.12)',
              boxShadow: '0 30px 70px rgba(0,0,0,0.6)',
              opacity: Math.min(1, t * 2),
              transform: `scale(${(1.6 - 0.6 * t) * (1 - pull)}) rotate(${tilt + pull * 240}deg)`,
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
            }}
          >
            <div>
              <div style={{fontSize: 30, color: colors.muted, fontWeight: 500}}>Payment sent</div>
              <div style={{fontSize: 46, color: colors.offWhite, fontWeight: 700}}>{what}</div>
            </div>
            <div style={{fontSize: 50, color: '#FF453A', fontWeight: 700}}>-{amount}</div>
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
