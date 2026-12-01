import type {ReactNode} from 'react';

type Props = {x: number; y: number; scale?: number; opacity?: number; turn?: number; tilt?: number; children: ReactNode};

/** Centres its children on a point, for pieces that fly out over the phone. */
export const Pop = ({x, y, scale = 1, opacity = 1, turn = 0, tilt = 0, children}: Props) => (
  <div style={{position: 'absolute', inset: 0, perspective: 1600, pointerEvents: 'none'}}>
    <div style={{position: 'absolute', left: x, top: y, opacity, width: 'max-content', transform: `translate(-50%, -50%) scale(${scale}) rotateY(${turn}deg) rotateZ(${tilt}deg)`}}>
      {children}
    </div>
  </div>
);
