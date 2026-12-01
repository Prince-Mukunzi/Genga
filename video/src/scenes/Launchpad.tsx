import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {at, Crop, Device, Ripple, Shot, Tilted} from '../Device';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Pop} from '../Pop';
import {Scrim, Stage} from '../Stage';
import {colors, font} from '../theme';

const k = 1320 / 921;

// Tile centres measured from the capture shown 921px wide.
const tiles = [
  {name: 'Internet', x: 127, to: {x: 290, y: 760}},
  {name: 'Calls', x: 349, to: {x: 790, y: 760}},
  {name: 'Electricity', x: 571, to: {x: 290, y: 1300}},
  {name: 'Balance', x: 793, to: {x: 790, y: 1300}},
];

const t = {open: 30, burst: 60, choose: 120, meter: 150, meterTap: 180, amount: 195, typed: 210, dialTap: 270, code: 285};

const code = '*720*1*04000123456#';

export const Launchpad = () => {
  const frame = useCurrentFrame();
  const arrive = pop(frame, 0, 15, 90);
  const burst = pop(frame, t.burst, 12, 100);
  const choose = ramp(frame, t.choose, t.choose + 22, Easing.inOut(Easing.cubic));
  const gone = ramp(frame, t.meter - 8, t.meter + 4);
  const meter = pop(frame, t.meter, 13, 110) * (1 - ramp(frame, t.amount - 8, t.amount));
  const amount = pop(frame, t.amount, 13, 110) * (1 - ramp(frame, t.code - 6, t.code + 6));
  const dial = pop(frame, t.code, 12, 110);
  const letters = Math.round(ramp(frame, t.code + 6, t.code + 46, Easing.linear) * code.length);
  const dim = frame >= t.meter - 8 ? 1 : Math.min(1, burst);
  const screenName = frame < t.open ? 'closed' : 'pad';

  return (
    <Stage length={390} hits={[t.burst, t.meter, t.code]} glow="237,234,228">
      <AbsoluteFill style={{opacity: 1 - dim * 0.84, filter: dim > 0.01 ? `blur(${dim * 10}px)` : 'none'}}>
        <Tilted y={mix(26, 0, arrive)} dy={(1 - arrive) * 400} scale={1 - dim * 0.08}>
          <Device>
            <Shot name={screenName} />
            <Ripple frame={frame} at={t.open - 4} x={1202} y={291} />
          </Device>
        </Tilted>
      </AbsoluteFill>

      {frame >= t.burst && gone < 1
        ? tiles.map((tile, i) => {
            const each = pop(frame, t.burst + i * 7.5, 11, 130);
            const picked = tile.name === 'Electricity';
            const from = at(tile.x * k, 735 * k);
            const x = mix(from.x, tile.to.x, each);
            const y = mix(from.y, tile.to.y, each);
            return (
              <Pop
                key={tile.name}
                x={picked ? mix(x, 540, choose) : x + (x - 540) * choose * 1.5}
                y={picked ? mix(y, 1030, choose) : y}
                scale={mix(0.8, picked ? 2.5 + choose * 1.1 : 2.5, each) * (picked ? 1 - gone * 0.5 : 1)}
                opacity={(picked ? 1 : 1 - choose) * (1 - gone)}
                turn={(1 - each) * 60}
              >
                <div style={{filter: `drop-shadow(0 14px 26px rgba(0,0,0,0.8)) ${picked && choose > 0 ? 'drop-shadow(0 0 14px rgba(255,214,10,0.8))' : ''}`}}>
                  <Crop name="pad" x={(tile.x - 84) * k} y={643 * k - 8} w={168 * k} h={162 * k} scale={720 / 1320} radius={40} />
                </div>
              </Pop>
            );
          })
        : null}

      {meter > 0.01 ? (
        <Pop x={540} y={mix(2100, 1100, meter)} scale={1} opacity={Math.min(1, meter * 2)}>
          <div style={{position: 'relative', borderRadius: 52, overflow: 'hidden', boxShadow: '0 50px 120px rgba(0,0,0,0.8)'}}>
            <Crop name="pad-meter" x={0} y={2214} w={1320} h={560} scale={980 / 1320} />
            {frame >= t.meterTap ? <div style={{position: 'absolute', left: 0, right: 0, top: ((2475 - 2214 - 70) * 980) / 1320, height: (140 * 980) / 1320, background: 'rgba(255,214,10,0.18)'}} /> : null}
          </div>
        </Pop>
      ) : null}

      {amount > 0.01 ? (
        <Pop x={540} y={mix(2100, 1100, amount)} scale={frame >= t.dialTap ? 1 - Math.exp(-(frame - t.dialTap) / 6) * 0.04 : 1} opacity={Math.min(1, amount * 2)}>
          <div style={{borderRadius: 52, overflow: 'hidden', boxShadow: '0 50px 120px rgba(0,0,0,0.8)'}}>
            <div style={{position: 'relative'}}>
              <Crop name="pad-amount" x={0} y={2167} w={1320} h={590} scale={980 / 1320} />
              <div style={{position: 'absolute', left: (258 * 980) / 1320, top: ((2378 - 2167) * 980) / 1320, width: (200 * 980) / 1320, height: (90 * 980) / 1320, background: '#1E1E22', display: 'flex', alignItems: 'center', paddingLeft: (10 * 980) / 1320, fontFamily: font, fontSize: (54 * 980) / 1320, color: colors.offWhite}}>
                {'5000'.slice(0, Math.max(0, Math.floor((frame - t.typed) / 15) + 1)) || <span style={{color: colors.muted}}>0</span>}
              </div>
            </div>
          </div>
        </Pop>
      ) : null}

      {frame >= t.code ? (
        <Pop x={540} y={1060} scale={0.7 + dial * 0.3} opacity={Math.min(1, dial * 2)}>
          <div style={{width: 1000, textAlign: 'center', fontFamily: font}}>
            <div style={{fontSize: 52, fontWeight: 600, color: colors.muted}}>Genga writes the code</div>
            <div style={{marginTop: 40, fontSize: 74, fontWeight: 800, color: '#FFD60A', whiteSpace: 'nowrap', fontVariantNumeric: 'tabular-nums', textShadow: '0 0 60px rgba(255,214,10,0.45)'}}>
              {code.slice(0, letters)}
              <span style={{color: 'transparent', textShadow: 'none'}}>{code.slice(letters)}</span>
            </div>
            <div style={{marginTop: 60, fontSize: 60, fontWeight: 600, color: colors.offWhite, opacity: ramp(frame, t.code + 52, t.code + 66)}}>Dials it and logs 5,000</div>
          </div>
        </Pop>
      ) : null}

      <Scrim />
      <Headline frame={frame} lines={['ONE TAP', 'AWAY']} from={4} to={t.burst - 4} top={48} size={128} />
      <Headline frame={frame} lines={['DATA AND', 'CALL PACKS']} from={t.burst} to={t.choose - 2} top={48} size={128} />
      <Headline frame={frame} lines={['BUY', 'ELECTRICITY']} from={t.choose + 2} to={t.code - 2} top={48} size={128} />
      <Headline frame={frame} lines={['NO CODES', 'TO MEMORISE']} from={t.code + 2} to={999} top={48} size={128} />
    </Stage>
  );
};
