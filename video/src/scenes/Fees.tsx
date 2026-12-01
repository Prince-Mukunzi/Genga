import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {AppCard} from '../AppCard';
import {Device, Ripple, Shot, Tilted} from '../Device';
import {Label, RollingNumber} from '../Figures';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {bump, Scrim, Stage} from '../Stage';
import {colors, font} from '../theme';

const t = {yes: 30, out: 36, fee: 60, merge: 90};
const gold = '#FFC93C';

export const Fees = () => {
  const frame = useCurrentFrame();
  const arrive = pop(frame, 0, 15, 90);
  const leave = ramp(frame, t.out, t.out + 20, Easing.in(Easing.cubic));
  const card = pop(frame, t.out + 4, 16, 90);
  const amount = pop(frame, t.out + 12, 16, 100);
  const fee = pop(frame, t.fee, 14, 130);
  const travel = ramp(frame, t.merge - 14, t.merge, Easing.in(Easing.cubic));
  const flare = bump(frame, t.merge);
  const detail = ramp(frame, t.merge + 20, t.merge + 36);
  const drift = ramp(frame, t.out, 180, Easing.linear);

  return (
    <Stage length={180} hits={[t.merge]} glow="255,201,60">
      {leave < 1 ? (
        <AbsoluteFill style={{opacity: 1 - leave}}>
          <Tilted y={mix(-18, 0, arrive)} dy={(1 - arrive) * 400 + leave * 900} scale={1 - leave * 0.15}>
            <Device>
              <Shot name="capture-fee" />
              <Ripple frame={frame} at={t.yes} x={660} y={2425} />
            </Device>
          </Tilted>
        </AbsoluteFill>
      ) : null}

      {frame >= t.out ? (
        <>
          <div style={{position: 'absolute', inset: 0, perspective: 1800}}>
            <div style={{position: 'absolute', left: 90, top: 450 - (1 - card) * 700, opacity: Math.min(1, card), transform: `rotateX(${mix(26, 8, drift)}deg) rotateY(${mix(-14, 9, drift)}deg) scale(${1 + flare * 0.025})`}}>
              <AppCard name="momo-242200" next="momo-239600" roll={ramp(frame, t.merge, t.merge + 20, Easing.bezier(0.7, 0, 0.15, 1))} sheen={ramp(frame, t.merge + 2, t.merge + 36)} width={900} glow="rgba(255,201,60,0.28)" />
            </div>
          </div>

          <div style={{position: 'absolute', left: 0, right: 0, top: 990 + (1 - amount) * 200, opacity: Math.min(1, amount)}}>
            <Label>{frame < t.merge ? 'You sent' : 'Left your wallet'}</Label>
            <div style={{transform: `scale(${1 + flare * 0.07})`, textShadow: `0 0 ${flare * 90}px ${gold}`}}>
              <RollingNumber frame={frame} from="2,500" to="2,600" at={t.merge - 2} size={290} />
            </div>
          </div>

          {frame >= t.fee && travel < 1 ? (
            <div style={{position: 'absolute', left: 0, right: 0, top: mix(1450, 1150, travel) + (1 - fee) * 140, opacity: Math.min(1, fee) * (1 - ramp(frame, t.merge - 5, t.merge)), transform: `scale(${1 - travel * 0.55})`, fontFamily: font, textAlign: 'center'}}>
              <div style={{fontSize: 150, fontWeight: 600, color: gold, letterSpacing: -4, textShadow: `0 0 60px rgba(255,201,60,0.5)`}}>+100</div>
              <Label color={gold}>MoMo fee</Label>
            </div>
          ) : null}

          <div style={{position: 'absolute', left: 150, right: 150, top: 1440, opacity: detail, transform: `translateY(${(1 - detail) * 40}px)`, fontFamily: font}}>
            <div style={{height: 2, background: `linear-gradient(90deg, transparent, rgba(255,201,60,0.7), transparent)`, transform: `scaleX(${detail})`}} />
            <div style={{display: 'flex', justifyContent: 'space-between', marginTop: 44, fontSize: 52, color: colors.muted}}>
              <span>
                Sent <b style={{color: colors.offWhite, fontWeight: 600}}>2,500</b>
              </span>
              <span>
                MoMo fee <b style={{color: gold, fontWeight: 600}}>100</b>
              </span>
            </div>
          </div>
        </>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['EVERY FEE', 'COUNTED']} from={4} to={999} top={48} size={128} />
    </Stage>
  );
};
