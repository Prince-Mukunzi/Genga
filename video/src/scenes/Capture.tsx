import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {at, Crop, Device, Ripple, Shot, Tilted} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Scrim, Stage} from '../Stage';
import {colors, font} from '../theme';

const t = {sms: 14, dive: 70, filled: 84, pick: 132, fee: 168, yes: 214, saved: 226};

export const Capture = () => {
  const frame = useCurrentFrame();

  const drop = pop(frame, t.sms, 12, 120);
  const dive = ramp(frame, t.dive, t.filled, Easing.in(Easing.cubic));
  const settle = ramp(frame, 0, t.filled);
  const amount = pop(frame, t.filled + 4, 12, 140);
  const amountBack = ramp(frame, t.pick - 20, t.pick - 6);
  const chip = pop(frame, t.pick + 4, 11, 160);
  const chipBack = ramp(frame, t.fee - 10, t.fee);
  const fee = pop(frame, t.fee + 12, 11, 170);
  const feeBack = ramp(frame, t.yes - 4, t.yes + 6);
  const row = pop(frame, t.saved + 6, 12, 150);

  const screenName = frame < t.filled ? 'closed' : frame < t.pick ? 'capture-filled' : frame < t.fee ? 'capture-picked' : frame < t.saved ? 'capture-fee' : 'home-after';
  const home = at(660, 846);

  return (
    <Stage length={270} hits={[t.filled, t.saved]}>
      <Tilted y={mix(24, 0, settle)} x={mix(10, 0, settle)} scale={1}>
        <Device>
          <Shot name={screenName} />
          <Ripple frame={frame} at={t.pick} x={616} y={1605} />
          <Ripple frame={frame} at={t.yes} x={660} y={2425} />
        </Device>
      </Tilted>

      <AbsoluteFill style={{background: colors.background, opacity: (frame < t.filled ? drop * 0.6 * (1 - dive) : 0)}} />

      {frame >= t.sms && frame < t.filled ? (
        <div style={{position: 'absolute', inset: 0, perspective: 1600, fontFamily: font}}>
          <div
            style={{
              position: 'absolute',
              left: 60,
              top: mix(-340, 720, drop) + dive * (home.y - 860),
              width: 960,
              boxSizing: 'border-box',
              padding: '44px 52px',
              borderRadius: 60,
              background: 'rgba(40,40,46,0.98)',
              border: '2px solid rgba(255,255,255,0.16)',
              boxShadow: '0 50px 110px rgba(0,0,0,0.7), 0 0 90px rgba(255,200,0,0.25)',
              transform: `rotateX(${dive * 88}deg) rotateZ(${(1 - drop) * -8}deg) scale(${1 - dive * 0.55})`,
              opacity: 1 - ramp(frame, t.filled - 5, t.filled),
            }}
          >
            <div style={{display: 'flex', justifyContent: 'space-between', fontSize: 34, color: colors.muted, fontWeight: 600}}>
              <span style={{color: '#FFCC00'}}>MoMo message</span>
              <span>now</span>
            </div>
            <div style={{marginTop: 18, fontSize: 56, lineHeight: 1.25, color: colors.offWhite, fontWeight: 600}}>
              You have paid RWF 3,500 for a moto ride. Fee RWF 100.
            </div>
          </div>
        </div>
      ) : null}

      {frame >= t.filled && frame < t.pick ? (
        <Pop x={540} y={mix(home.y, 820, amount * (1 - amountBack))} scale={mix(0.55, 1.5, amount * (1 - amountBack))} opacity={1 - amountBack} turn={(1 - amount) * 30}>
          <div style={{fontFamily: font, fontSize: 200, fontWeight: 700, color: colors.offWhite, letterSpacing: -6, textShadow: '0 20px 90px black, 0 0 70px rgba(255,69,58,0.5)'}}>3,500</div>
        </Pop>
      ) : null}

      {frame >= t.pick && frame < t.fee ? (
        <Pop x={mix(at(619, 1606).x, 540, chip * (1 - chipBack))} y={mix(at(619, 1606).y, 1060, chip * (1 - chipBack))} scale={mix(1, 2.6, chip * (1 - chipBack))} opacity={1 - chipBack} turn={(1 - chip) * -40}>
          <div style={{filter: 'drop-shadow(0 20px 40px rgba(0,0,0,0.8))'}}>
            <Crop name="capture-picked" x={434} y={1540} w={372} h={134} scale={720 / 1320} radius={67} />
          </div>
        </Pop>
      ) : null}

      {frame >= t.fee + 12 && feeBack < 1 ? (
        <Pop x={540} y={760} scale={fee * (1 + feeBack * 0.5)} opacity={1 - feeBack} turn={(1 - fee) * 50}>
          <div style={{fontFamily: font, fontSize: 130, fontWeight: 800, color: '#17171A', background: '#FF9F0A', borderRadius: 100, padding: '24px 70px', whiteSpace: 'nowrap', boxShadow: '0 30px 90px rgba(255,159,10,0.45)'}}>
            + 100 fee
          </div>
        </Pop>
      ) : null}

      {frame >= t.saved + 6 ? (
        <Pop x={540} y={mix(at(660, 1450).y, 1060, row)} scale={mix(1, 1.55, row)} opacity={1} turn={(1 - row) * 35}>
          <div style={{borderRadius: 26, overflow: 'hidden', boxShadow: '0 40px 100px rgba(0,0,0,0.85), 0 0 0 1.5px rgba(255,255,255,0.18)'}}>
            <Crop name="home-after" x={60} y={1400} w={1200} h={180} scale={720 / 1320} />
          </div>
        </Pop>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['A TEXT', 'ARRIVES']} from={6} to={t.filled - 2} top={48} size={128} />
      <Headline frame={frame} lines={['ALREADY', 'FILLED IN']} from={t.filled + 2} to={t.fee - 2} top={48} size={128} />
      <Headline frame={frame} lines={['FEES', 'COUNTED']} from={t.fee + 2} to={t.saved - 2} top={48} size={128} />
      <Headline frame={frame} lines={['LOGGED']} from={t.saved + 2} to={999} top={110} size={170} />
    </Stage>
  );
};

type PopProps = {x: number; y: number; scale: number; opacity: number; turn: number; children: React.ReactNode};

const Pop = ({x, y, scale, opacity, turn, children}: PopProps) => (
  <div style={{position: 'absolute', inset: 0, perspective: 1600}}>
    <div style={{position: 'absolute', left: x, top: y, opacity, transform: `translate(-50%, -50%) scale(${scale}) rotateY(${turn}deg)`}}>{children}</div>
  </div>
);
