import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {AppCard} from '../AppCard';
import {at, Crop, Device, Shot, Tilted} from '../Device';
import {Label, RollingNumber} from '../Figures';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Pop} from '../Pop';
import {bump, Scrim, Stage} from '../Stage';
import {colors, font} from '../theme';

const t = {out: 36, button: 75, tap: 105, synced: 120, home: 180};
const gold = '#FFC93C';
const green = '#30D158';

export const Sync = () => {
  const frame = useCurrentFrame();
  const arrive = pop(frame, 0, 15, 90);
  const leave = ramp(frame, t.out, t.out + 20, Easing.in(Easing.cubic));
  const card = pop(frame, t.out + 4, 16, 90);
  const says = pop(frame, t.out + 18, 15, 110);
  const button = pop(frame, t.button, 13, 140);
  const flight = ramp(frame, t.tap + 2, t.synced, Easing.bezier(0.6, 0, 0.8, 0.4));
  const done = pop(frame, t.synced + 4, 14, 130);
  const flare = bump(frame, t.synced);
  const away = ramp(frame, t.home - 6, t.home + 14, Easing.in(Easing.cubic));
  const phone = pop(frame, t.home, 15, 100);
  const row = pop(frame, t.home + 18, 13, 130);
  const spin = ramp(frame, t.tap, t.synced + 4, Easing.inOut(Easing.cubic));
  const isSynced = frame >= t.synced;

  return (
    <Stage length={240} hits={[t.synced]} glow={isSynced ? '48,209,88' : '255,201,60'}>
      {leave < 1 ? (
        <AbsoluteFill style={{opacity: 1 - leave}}>
          <Tilted y={mix(18, 0, arrive)} dy={(1 - arrive) * 400 + leave * 900} scale={1 - leave * 0.15}>
            <Device>
              <Shot name="sync-dialog" />
            </Device>
          </Tilted>
        </AbsoluteFill>
      ) : null}

      {frame >= t.out && away < 1 ? (
        <AbsoluteFill style={{opacity: 1 - away, transform: `translateY(${-away * 300}px) scale(${1 - away * 0.12})`}}>
          <div style={{position: 'absolute', inset: 0, perspective: 1800}}>
            <div style={{position: 'absolute', left: 90, top: 450 - (1 - card) * 700, opacity: Math.min(1, card), transform: `rotateX(8deg) rotateY(${Math.sin(frame / 40) * 7}deg) scale(${1 + flare * 0.035})`}}>
              <AppCard
                name="momo-239600"
                next="momo-236000"
                roll={ramp(frame, t.synced, t.synced + 20, Easing.bezier(0.7, 0, 0.15, 1))}
                sheen={ramp(frame, t.synced + 2, t.synced + 38)}
                width={900}
                glow={isSynced ? 'rgba(48,209,88,0.4)' : 'rgba(255,201,60,0.24)'}
              />
            </div>
          </div>

          <svg width="200" height="200" viewBox="0 0 100 100" style={{position: 'absolute', left: 440, top: 905, opacity: Math.min(1, says), transform: `scale(${1 + flare * 0.18})`}}>
            <circle cx="50" cy="50" r="42" fill="none" stroke="rgba(237,234,228,0.14)" strokeWidth="3" />
            <circle cx="50" cy="50" r="42" fill="none" stroke={isSynced ? green : gold} strokeWidth="3.5" strokeLinecap="round" strokeDasharray="264" strokeDashoffset={264 * (isSynced ? 0 : 1 - Math.max(0.16, spin))} transform={`rotate(${-90 + spin * 360 + (isSynced ? 0 : frame * 2)} 50 50)`} />
            {isSynced ? (
              <path d="M33 51l12 12 23-25" fill="none" stroke={green} strokeWidth="6" strokeLinecap="round" strokeLinejoin="round" strokeDasharray="56" strokeDashoffset={56 * (1 - ramp(frame, t.synced + 4, t.synced + 20))} />
            ) : (
              <g fill="none" stroke={gold} strokeWidth="4.5" strokeLinecap="round" strokeLinejoin="round" transform={`rotate(${spin * 360} 50 50)`}>
                <path d="M35 46a16 16 0 0 1 28-7M65 54a16 16 0 0 1-28 7" />
                <path d="M64 29v11H53M36 71V60h11" />
              </g>
            )}
          </svg>

          <div style={{position: 'absolute', left: 0, right: 0, top: mix(1160, 500, flight), opacity: Math.min(1, says) * (1 - ramp(frame, t.synced - 5, t.synced)), transform: `translateY(${(1 - says) * 180}px) scale(${1 - flight * 0.6})`}}>
            <Label>MoMo says</Label>
            <RollingNumber frame={0} from="236,000" to="236,000" at={0} size={220} color={gold} />
          </div>

          {isSynced ? (
            <div style={{position: 'absolute', left: 0, right: 0, top: 1170, opacity: Math.min(1, done), transform: `translateY(${(1 - done) * 80}px)`, textAlign: 'center', fontFamily: font}}>
              <Label color={green}>In sync</Label>
              <div style={{marginTop: 18, fontSize: 56, color: colors.muted}}>The 3,600 difference is logged</div>
            </div>
          ) : null}

          {frame >= t.button && !isSynced ? (
            <div style={{position: 'absolute', left: 170, right: 170, top: 1520 + (1 - button) * 200, opacity: Math.min(1, button) * (1 - ramp(frame, t.synced - 8, t.synced)), transform: `scale(${frame >= t.tap ? 1 - bump(frame, t.tap) * 0.07 : 1})`}}>
              <div style={{height: 150, borderRadius: 100, background: colors.offWhite, color: '#17171A', display: 'flex', alignItems: 'center', justifyContent: 'center', fontFamily: font, fontSize: 56, fontWeight: 600, boxShadow: `0 30px 80px rgba(0,0,0,0.6), 0 0 ${bump(frame, t.tap) * 100}px ${gold}`}}>Use MoMo balance</div>
            </div>
          ) : null}
        </AbsoluteFill>
      ) : null}

      {frame >= t.home ? (
        <>
          <Tilted y={mix(-22, -4, phone)} x={mix(12, 2, phone)} dy={(1 - phone) * 1200}>
            <Device>
              <Shot name="home-synced" />
            </Device>
          </Tilted>
          {frame >= t.home + 18 ? (
            <Pop x={540} y={mix(at(660, 1490).y, 1080, row)} scale={mix(1, 1.55, row)} turn={(1 - row) * 35}>
              <div style={{borderRadius: 26, overflow: 'hidden', boxShadow: '0 40px 100px rgba(0,0,0,0.85), 0 0 0 1.5px rgba(255,255,255,0.18)'}}>
                <Crop name="home-synced" x={60} y={1400} w={1200} h={180} scale={720 / 1320} />
              </div>
            </Pop>
          ) : null}
        </>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['BALANCE', 'OFF?']} from={4} to={t.tap - 2} top={48} size={128} />
      <Headline frame={frame} lines={['SYNC IN', 'ONE TAP']} from={t.tap} to={999} top={48} size={128} />
    </Stage>
  );
};
