import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {at, Crop, Device, Ripple, Shot, Tilted} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Notification, transfer} from '../Notification';
import {Pop} from '../Pop';
import {Scrim, Stage} from '../Stage';
import {colors, font} from '../theme';

const message = transfer('2500', 'Jean SAMPLE', '250788000666', '09:41:07', 100, 236000);

const t = {sms: 15, dive: 76, filled: 90, pick: 150};

export const Capture = () => {
  const frame = useCurrentFrame();
  const drop = pop(frame, t.sms, 12, 120);
  const dive = ramp(frame, t.dive, t.filled, Easing.in(Easing.cubic));
  const settle = ramp(frame, 0, t.filled);
  const amount = pop(frame, t.filled + 4, 12, 140) * (1 - ramp(frame, t.pick - 20, t.pick - 6));
  const chip = pop(frame, t.pick + 4, 11, 160);
  const home = at(660, 846);
  const chipFrom = at(229, 1607);
  const screenName = frame < t.filled ? 'home-after' : frame < t.pick ? 'capture-filled' : 'capture-picked';

  return (
    <Stage length={210} hits={[t.filled]}>
      <Tilted y={mix(24, 0, settle)} x={mix(10, 0, settle)}>
        <Device>
          <Shot name={screenName} />
          <Ripple frame={frame} at={t.pick} x={229} y={1607} />
        </Device>
      </Tilted>
      <AbsoluteFill style={{background: colors.background, opacity: frame < t.filled ? drop * 0.65 * (1 - dive) : 0}} />

      {frame >= t.sms && frame < t.filled ? (
        <div style={{position: 'absolute', inset: 0, perspective: 1600}}>
          <div
            style={{
              position: 'absolute',
              left: 60,
              top: mix(-420, 700, drop) + dive * (home.y - 860),
              opacity: 1 - ramp(frame, t.filled - 5, t.filled),
              transform: `rotateX(${dive * 88}deg) scale(${1 - dive * 0.55})`,
            }}
          >
            <Notification body={message} style={{boxShadow: '0 50px 110px rgba(0,0,0,0.7), 0 0 90px rgba(255,200,0,0.3)'}} />
          </div>
        </div>
      ) : null}

      {frame >= t.filled && frame < t.pick ? (
        <Pop x={540} y={mix(home.y, 820, amount)} scale={mix(0.55, 1.5, amount)} opacity={Math.min(1, amount * 3)}>
          <div style={{fontFamily: font, fontSize: 200, fontWeight: 700, color: colors.offWhite, letterSpacing: -6, textShadow: '0 20px 90px black, 0 0 70px rgba(255,69,58,0.5)'}}>2,500</div>
        </Pop>
      ) : null}

      {frame >= t.pick ? (
        <Pop x={mix(chipFrom.x, 540, chip)} y={mix(chipFrom.y, 1060, chip)} scale={mix(1, 2.6, chip)} turn={(1 - chip) * -40}>
          <div style={{filter: 'drop-shadow(0 20px 40px rgba(0,0,0,0.8))'}}>
            <Crop name="capture-picked" x={45} y={1540} w={368} h={134} scale={720 / 1320} radius={67} />
          </div>
        </Pop>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['A TEXT', 'ARRIVES']} from={4} to={t.filled - 2} top={48} size={128} />
      <Headline frame={frame} lines={['ALREADY', 'FILLED IN']} from={t.filled + 2} to={t.pick - 2} top={48} size={128} />
      <Headline frame={frame} lines={['PICK ONE', 'AND SAVE']} from={t.pick + 2} to={999} top={48} size={128} />
    </Stage>
  );
};
