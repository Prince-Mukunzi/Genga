import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {Device, Ripple, Shot, Tilted} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Pop} from '../Pop';
import {Scrim, Stage} from '../Stage';
import {colors, font} from '../theme';

const t = {yes: 40, receipt: 48, fee: 80, total: 116};

const Line = ({label, value, color, progress}: {label: string; value: string; color: string; progress: number}) => (
  <div style={{display: 'flex', justifyContent: 'space-between', alignItems: 'baseline', opacity: Math.min(1, progress * 1.5), transform: `translateX(${(1 - progress) * 420}px)`}}>
    <span style={{fontSize: 54, fontWeight: 500, color: colors.muted}}>{label}</span>
    <span style={{fontSize: 96, fontWeight: 700, color}}>{value}</span>
  </div>
);

export const Fees = () => {
  const frame = useCurrentFrame();
  const arrive = pop(frame, 0, 15, 90);
  const card = pop(frame, t.receipt, 13, 100);
  const count = ramp(frame, t.total, t.total + 28, Easing.out(Easing.cubic));
  const stamp = pop(frame, t.total, 9, 170);
  const total = Math.round(2500 + 100 * count);

  return (
    <Stage length={180} hits={[t.total]} glow="255,159,10">
      <AbsoluteFill style={{opacity: 1 - Math.min(1, card) * 0.85, filter: card > 0.01 ? `blur(${Math.min(1, card) * 10}px)` : 'none'}}>
        <Tilted y={mix(-20, 0, arrive)} dy={(1 - arrive) * 400} scale={1 - card * 0.1}>
          <Device>
            <Shot name="capture-fee" />
            <Ripple frame={frame} at={t.yes} x={660} y={2425} />
          </Device>
        </Tilted>
      </AbsoluteFill>

      {frame >= t.receipt ? (
        <Pop x={540} y={mix(1900, 1030, card)} opacity={Math.min(1, card * 2)} tilt={(1 - card) * 8}>
          <div style={{width: 940, boxSizing: 'border-box', padding: '70px 70px 60px', borderRadius: 72, background: '#1E1E22', border: '2px solid rgba(255,255,255,0.1)', fontFamily: font, boxShadow: '0 60px 140px rgba(0,0,0,0.75)', display: 'flex', flexDirection: 'column', gap: 34, overflow: 'hidden'}}>
            <Line label="You sent" value="2,500" color={colors.offWhite} progress={pop(frame, t.receipt + 8, 13, 140)} />
            <Line label="MoMo fee" value="+ 100" color="#FF9F0A" progress={pop(frame, t.fee, 11, 150)} />
            <div style={{height: 0, borderTop: '5px dashed rgba(237,234,228,0.3)'}} />
            <div style={{textAlign: 'center', transform: `scale(${frame < t.total ? 0.9 : 0.9 + stamp * 0.1})`, opacity: frame < t.total ? 0.25 : 1}}>
              <div style={{fontSize: 50, fontWeight: 500, color: colors.muted}}>Left your wallet</div>
              <div style={{fontSize: 220, fontWeight: 800, letterSpacing: -8, color: colors.offWhite, fontVariantNumeric: 'tabular-nums'}}>{total.toLocaleString('en-US')}</div>
            </div>
          </div>
        </Pop>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['EVERY FEE', 'COUNTED']} from={4} to={999} top={48} size={128} />
    </Stage>
  );
};
