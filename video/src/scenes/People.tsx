import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {Device, Ripple, Shot, Tilted} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Scrim, Stage} from '../Stage';
import {colors, font} from '../theme';

const members = [
  {name: 'Aline', paid: true},
  {name: 'Eric', paid: true},
  {name: 'You', paid: true},
  {name: 'Diane', paid: false},
  {name: 'Kevin', paid: false},
];

const t = {burst: 62, pays: 112, back: 150};

export const People = () => {
  const frame = useCurrentFrame();
  const arrive = pop(frame, 0, 15, 80);
  const open = pop(frame, t.burst, 13, 90);
  const close = ramp(frame, t.back, t.back + 18, Easing.in(Easing.cubic));
  const spread = open * (1 - close);
  const spin = ramp(frame, t.burst, t.back + 18, Easing.linear) * 1.5;
  const screenName = frame < 36 ? 'people' : frame < t.pays ? 'group' : 'group-paid';

  return (
    <Stage length={180} hits={[t.burst, t.pays]} glow="48,209,88">
      <AbsoluteFill style={{opacity: 1 - spread * 0.82, filter: spread > 0.01 ? `blur(${Math.min(1, spread) * 10}px)` : 'none'}}>
        <Tilted y={mix(-30, -6, arrive) + close * 6} x={mix(14, 3, arrive)} scale={1 - spread * 0.12} dy={(1 - arrive) * 500}>
          <Device>
            <Shot name={screenName} />
            <Ripple frame={frame} at={36} x={660} y={1635} />
          </Device>
        </Tilted>
      </AbsoluteFill>

      {frame >= t.burst && spread > 0.01 ? (
        <div style={{position: 'absolute', inset: 0, fontFamily: font}}>
          <div style={{position: 'absolute', left: 0, right: 0, top: 960, textAlign: 'center', transform: `translateY(-50%) scale(${spread})`}}>
            <div style={{fontSize: 150, fontWeight: 700, color: colors.offWhite, letterSpacing: -4}}>100,000</div>
            <div style={{fontSize: 46, color: colors.muted, fontWeight: 500}}>Friday circle</div>
          </div>
          {members.map((member, i) => {
            const angle = (i / members.length) * Math.PI * 2 - Math.PI / 2 + spin;
            const paid = member.paid || (member.name === 'Diane' && frame >= t.pays);
            const flip = member.name === 'Diane' ? pop(frame, t.pays, 9, 170) : 0;
            return (
              <div
                key={member.name}
                style={{
                  position: 'absolute',
                  left: 540 + Math.cos(angle) * 390 * spread - 100,
                  top: 960 + Math.sin(angle) * 520 * spread - 100,
                  width: 200,
                  textAlign: 'center',
                  transform: `scale(${spread * (1 + Math.sin(flip * Math.PI) * 0.25)})`,
                }}
              >
                <div
                  style={{
                    width: 200,
                    height: 200,
                    borderRadius: '50%',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    fontSize: 84,
                    fontWeight: 700,
                    background: member.name === 'You' ? colors.offWhite : '#242429',
                    color: member.name === 'You' ? '#17171A' : colors.offWhite,
                    border: `8px solid ${paid ? '#30D158' : 'rgba(255,255,255,0.16)'}`,
                    boxSizing: 'border-box',
                    boxShadow: paid ? '0 0 70px rgba(48,209,88,0.45)' : '0 30px 60px rgba(0,0,0,0.6)',
                  }}
                >
                  {member.name[0]}
                </div>
                <div style={{marginTop: 14, fontSize: 40, fontWeight: 600, color: colors.offWhite}}>{member.name}</div>
                <div style={{fontSize: 34, fontWeight: 600, color: paid ? '#30D158' : colors.muted}}>{paid ? 'Paid' : '20,000'}</div>
              </div>
            );
          })}
        </div>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['SPLIT', 'THE BILL']} from={4} to={t.burst - 6} top={48} size={128} />
      <Headline frame={frame} lines={['SAVE', 'TOGETHER']} from={t.burst} to={999} top={48} size={128} />
    </Stage>
  );
};
