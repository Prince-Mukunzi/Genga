import type {ComponentType, ReactNode} from 'react';
import {AbsoluteFill, Audio, Easing, Sequence, staticFile, useCurrentFrame} from 'remotion';
import {ramp} from './motion';
import {Capture} from './scenes/Capture';
import {Close} from './scenes/Close';
import {Hook} from './scenes/Hook';
import {Keypad} from './scenes/Keypad';
import {Recurring} from './scenes/Recurring';
import {Banks} from './scenes/Banks';
import {Fees} from './scenes/Fees';
import {Launchpad} from './scenes/Launchpad';
import {Sync} from './scenes/Sync';
import {Reports} from './scenes/Reports';
import {WalletScene} from './scenes/WalletScene';
import {colors} from './theme';

const WhipOut = ({length, children}: {length: number; children: ReactNode}) => {
  const frame = useCurrentFrame();
  const leave = ramp(frame, length - 10, length, Easing.in(Easing.cubic));
  return (
    <AbsoluteFill style={{opacity: 1 - leave, filter: leave > 0 ? `blur(${leave * 18}px)` : 'none', transform: `translateY(${-leave * 520}px)`}}>
      {children}
    </AbsoluteFill>
  );
};

const Wallet = () => (
  <WhipOut length={390}>
    <WalletScene />
  </WhipOut>
);

export const scenes: {id: string; length: number; scene: ComponentType}[] = [
  {id: 'Hook', length: 180, scene: Hook},
  {id: 'Wallet', length: 390, scene: Wallet},
  {id: 'Banks', length: 240, scene: Banks},
  {id: 'Capture', length: 210, scene: Capture},
  {id: 'Fees', length: 180, scene: Fees},
  {id: 'Sync', length: 240, scene: Sync},
  {id: 'Keypad', length: 180, scene: Keypad},
  {id: 'Launchpad', length: 390, scene: Launchpad},
  {id: 'Recurring', length: 180, scene: Recurring},
  {id: 'Reports', length: 180, scene: Reports},
  {id: 'Close', length: 210, scene: Close},
];

export const reelLength = scenes.reduce((sum, item) => sum + item.length, 0);

export const Reel = () => {
  let from = 0;
  return (
    <AbsoluteFill style={{background: colors.background}}>
      <Audio src={staticFile('beat.wav')} />
      {scenes.map(({id, length, scene: Scene}) => {
        const start = from;
        from += length;
        return (
          <Sequence key={id} name={id} from={start} durationInFrames={length}>
            <Scene />
          </Sequence>
        );
      })}
    </AbsoluteFill>
  );
};
