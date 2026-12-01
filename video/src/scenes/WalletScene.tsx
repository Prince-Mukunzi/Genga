import {AbsoluteFill, Easing, useCurrentFrame} from 'remotion';
import {Balance} from '../Balance';
import {Cards} from '../Cards';
import {Headline} from '../Headline';
import {mix, pop, ramp} from '../motion';
import {Phone} from '../Phone';
import {beat, colors} from '../theme';

const bump = (frame: number, at: number) => (frame < at ? 0 : Math.exp(-(frame - at) / 7));

export const WalletScene = () => {
  const frame = useCurrentFrame();

  const arrive = pop(frame, 0, 15, 70);
  // The phone must be flat and unscaled at lift and landing so the card layers register.
  const square = ramp(frame, 96, beat.lift - 6, Easing.inOut(Easing.cubic));
  const recede = ramp(frame, beat.lift + 4, beat.roll + 10) * (1 - ramp(frame, beat.fall - 10, beat.land - 8, Easing.inOut(Easing.cubic)));
  const finale = ramp(frame, beat.land + 14, 372);

  const tilt = 1 - square;
  const rotateY = mix(-26, -52, 1 - arrive) * tilt + finale * -12;
  const rotateX = mix(10, 28, 1 - arrive) * tilt + finale * 5;
  const rise = (1 - arrive) * 900;
  const scale = (1 - recede * 0.2) * (1 - bump(frame, beat.tap) * 0.025) * (1 - finale * 0.08);

  const shake = bump(frame, beat.lift) * 16 + bump(frame, beat.land + 4) * 20;
  const jolt = `translate(${Math.sin(frame * 2.9) * shake}px, ${Math.cos(frame * 3.7) * shake}px)`;
  const flash = bump(frame, beat.lift) * 0.3 + bump(frame, beat.land + 4) * 0.2;
  const glow = 0.12 + ramp(frame, beat.lift, beat.lift + 30) * 0.14;

  return (
    <AbsoluteFill style={{background: colors.background, overflow: 'hidden'}}>
      
      <AbsoluteFill style={{background: `radial-gradient(circle at 50% ${38 + Math.sin(frame / 50) * 6}%, rgba(237,234,228,${glow}), transparent 55%)`}} />
      <AbsoluteFill style={{transform: jolt}}>
        <AbsoluteFill style={{perspective: 2200, opacity: 1 - recede * 0.78, filter: recede > 0.01 ? `blur(${recede * 9}px)` : 'none'}}>
          <AbsoluteFill style={{transformOrigin: '540px 1112px', transform: `translateY(${rise + finale * 150}px) scale(${scale}) rotateX(${rotateX}deg) rotateY(${rotateY}deg)`}}>
            <Phone frame={frame} emptied={frame >= beat.lift && frame < beat.land + 6 ? 1 : 0} />
          </AbsoluteFill>
        </AbsoluteFill>
        {frame < beat.land + 6 ? <Cards frame={frame} /> : null}
        <Balance frame={frame} />
      </AbsoluteFill>
      <AbsoluteFill style={{background: `linear-gradient(${colors.background} 6%, rgba(12,12,14,0.85) 14%, transparent 24%)`, opacity: Math.max(1 - square, finale)}} />
      <Headline frame={frame} lines={['ALL YOUR', 'MONEY']} from={8} to={beat.lift - 4} top={48} size={128} />
      <Headline frame={frame} lines={['ONE', 'WALLET']} from={beat.land + 8} to={600} top={56} size={136} />
      <AbsoluteFill style={{background: 'white', opacity: flash, mixBlendMode: 'overlay'}} />
    </AbsoluteFill>
  );
};
