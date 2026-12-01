import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {at, Crop, Device, Ripple, Shot, Tilted} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Pop} from '../Pop';
import {Scrim, Stage} from '../Stage';
import {colors, font} from '../theme';

const t = {split: 46, tap: 112, merge: 120, home: 170};

const Balance = ({source, value, accent}: {source: string; value: string; accent: string}) => (
  <div style={{width: 900, boxSizing: 'border-box', padding: '44px 56px', borderRadius: 64, background: '#1E1E22', border: `4px solid ${accent}`, fontFamily: font, textAlign: 'center', boxShadow: `0 40px 100px rgba(0,0,0,0.7), 0 0 80px ${accent}44`}}>
    <div style={{fontSize: 52, fontWeight: 600, color: accent}}>{source}</div>
    <div style={{fontSize: 160, fontWeight: 800, letterSpacing: -5, color: colors.offWhite, fontVariantNumeric: 'tabular-nums'}}>{value}</div>
  </div>
);

export const Sync = () => {
  const frame = useCurrentFrame();
  const arrive = pop(frame, 0, 15, 90);
  const split = pop(frame, t.split, 13, 110);
  const merge = ramp(frame, t.merge, t.merge + 16, Easing.in(Easing.cubic));
  const synced = pop(frame, t.merge + 16, 9, 150);
  const home = ramp(frame, t.home, t.home + 16, Easing.inOut(Easing.cubic));
  const row = pop(frame, t.home + 22, 12, 140);
  const away = Math.min(1, split) * (1 - home);
  const gapPill = pop(frame, t.split + 22, 10, 160) * (1 - merge);

  return (
    <Stage length={240} hits={[t.split, t.merge + 16]} glow={frame > t.merge + 16 ? '48,209,88' : '255,204,0'}>
      <AbsoluteFill style={{opacity: 1 - away * 0.86, filter: away > 0.01 ? `blur(${away * 10}px)` : 'none'}}>
        <Tilted y={mix(18, 0, arrive)} dy={(1 - arrive) * 400} scale={1 - away * 0.1}>
          <Device>
            <Shot name={frame < t.home ? 'sync-dialog' : 'home-synced'} />
            <Ripple frame={frame} at={t.tap} x={660} y={2425} />
          </Device>
        </Tilted>
      </AbsoluteFill>

      {frame >= t.split && frame < t.merge + 16 ? (
        <>
          <Pop x={540} y={mix(1500, mix(720, 1040, merge), split)} opacity={Math.min(1, split * 2)} tilt={mix(-3, 0, merge)}>
            <Balance source="MoMo says" value="236,000" accent="#FFCC00" />
          </Pop>
          <Pop x={540} y={mix(1700, mix(1420, 1040, merge), split)} opacity={Math.min(1, split * 2) * (1 - merge)} tilt={mix(3, 0, merge)}>
            <Balance source="Genga shows" value="239,600" accent="#86868B" />
          </Pop>
          <Pop x={540} y={1070} scale={gapPill}>
            <div style={{fontFamily: font, fontSize: 66, fontWeight: 800, color: 'white', background: '#FF453A', borderRadius: 100, padding: '16px 52px', whiteSpace: 'nowrap'}}>3,600 off</div>
          </Pop>
        </>
      ) : null}

      {frame >= t.merge + 16 && home < 1 ? (
        <Pop x={540} y={1040} scale={(0.75 + synced * 0.25) * (1 - home * 0.5)} opacity={1 - home}>
          <div style={{display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 40}}>
            <svg width="230" height="230" viewBox="0 0 100 100" style={{transform: `scale(${synced})`}}>
              <circle cx="50" cy="50" r="50" fill="#30D158" />
              <path d="M28 52l15 15 30-32" fill="none" stroke="#0C0C0E" strokeWidth="10" strokeLinecap="round" strokeLinejoin="round" strokeDasharray="70" strokeDashoffset={70 * (1 - ramp(frame, t.merge + 20, t.merge + 38))} />
            </svg>
            <Balance source="In sync" value="236,000" accent="#30D158" />
          </div>
        </Pop>
      ) : null}

      {frame >= t.home + 22 ? (
        <Pop x={540} y={mix(at(660, 1490).y, 1080, row)} scale={mix(1, 1.55, row)} turn={(1 - row) * 35}>
          <div style={{borderRadius: 26, overflow: 'hidden', boxShadow: '0 40px 100px rgba(0,0,0,0.85), 0 0 0 1.5px rgba(255,255,255,0.18)'}}>
            <Crop name="home-synced" x={60} y={1400} w={1200} h={180} scale={720 / 1320} />
          </div>
        </Pop>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['BALANCE', 'OFF?']} from={4} to={t.merge - 2} top={48} size={128} />
      <Headline frame={frame} lines={['SYNC IN', 'ONE TAP']} from={t.merge} to={999} top={48} size={128} />
    </Stage>
  );
};
