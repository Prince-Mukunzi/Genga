import {AbsoluteFill, Easing, Img, staticFile, useCurrentFrame} from 'remotion';
import {mix, pop, ramp} from '../motion';
import {bump} from '../Stage';
import {card, colors, font} from '../theme';

const cards = [
  {name: 'momo', angle: -2.2},
  {name: 'bk', angle: 0.2},
  {name: 'equity', angle: 2.4},
];

const merge = 60;

export const Close = () => {
  const frame = useCurrentFrame();
  const gather = ramp(frame, 6, merge, Easing.in(Easing.cubic));
  const logo = pop(frame, merge, 10, 130);
  const name = pop(frame, merge + 16, 13, 150);
  const line = ramp(frame, merge + 40, merge + 62);
  const flash = bump(frame, merge);

  return (
    <AbsoluteFill style={{background: colors.background, fontFamily: font, overflow: 'hidden'}}>
      <AbsoluteFill style={{background: `radial-gradient(circle at 50% 44%, rgba(237,234,228,${0.14 + flash * 0.2}), transparent 55%)`}} />
      {frame < merge
        ? cards.map((item, i) => {
            const enter = pop(frame, i * 5, 12, 120);
            const angle = item.angle + gather * 5.5;
            const radius = mix(1500, 520, enter) * (1 - gather);
            const scale = (0.62 - gather * 0.5) * enter;
            return (
              <Img
                key={item.name}
                src={staticFile(`card-${item.name}.png`)}
                style={{
                  position: 'absolute',
                  left: 540 - card.width / 2 + Math.cos(angle) * radius,
                  top: 850 - card.height / 2 + Math.sin(angle) * radius,
                  width: card.width,
                  height: card.height,
                  borderRadius: card.radius,
                  transform: `scale(${scale}) rotate(${angle * 40}deg)`,
                  boxShadow: '0 50px 100px rgba(0,0,0,0.6)',
                }}
              />
            );
          })
        : null}
      {frame >= merge ? (
        <>
          <div
            style={{
              position: 'absolute',
              left: 540,
              top: 780,
              width: 200 + ramp(frame, merge, merge + 36) * 1900,
              height: 200 + ramp(frame, merge, merge + 36) * 1900,
              transform: 'translate(-50%, -50%)',
              borderRadius: '50%',
              border: '6px solid rgba(237,234,228,0.7)',
              opacity: 1 - ramp(frame, merge, merge + 36),
            }}
          />
          <Img
            src={staticFile('logo.png')}
            style={{position: 'absolute', left: 340, top: 595, width: 400, transform: `scale(${logo}) rotate(${(1 - logo) * -220}deg)`, filter: 'drop-shadow(0 0 70px rgba(237,234,228,0.35))'}}
          />
          <div style={{position: 'absolute', top: 1070, width: '100%', textAlign: 'center'}}>
            <div style={{fontSize: 220, fontWeight: 800, letterSpacing: -8, color: colors.offWhite, opacity: Math.min(1, name), transform: `translateY(${(1 - name) * 120}px)`}}>Genga</div>
            <div style={{fontSize: 64, fontWeight: 500, color: colors.muted, opacity: line, transform: `translateY(${(1 - line) * 40}px)`}}>Know your money.</div>
          </div>
        </>
      ) : null}
      <AbsoluteFill style={{background: 'white', opacity: flash * 0.25, mixBlendMode: 'overlay'}} />
    </AbsoluteFill>
  );
};
