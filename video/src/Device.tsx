import type {CSSProperties, ReactNode} from 'react';
import {Img, staticFile} from 'remotion';
import {colors, screen} from './theme';

const bezel = 16;

export const fill = {position: 'absolute', inset: 0, width: '100%', height: '100%'} as const;

export const Shot = ({name, style}: {name: string; style?: CSSProperties}) => (
  <Img src={staticFile(`${name}.png`)} style={{...fill, ...style}} />
);

/** Maps a pixel of a 1320x2868 capture to the composition when the phone is flat. */
export const at = (x: number, y: number) => ({x: screen.left + x * screen.scale, y: screen.top + y * screen.scale});

export const Device = ({children}: {children: ReactNode}) => (
  <div
    style={{
      position: 'absolute',
      left: screen.left - bezel,
      top: screen.top - bezel,
      padding: bezel,
      borderRadius: 118,
      background: 'linear-gradient(145deg, #4a4a52, #141417 30%, #09090b 70%, #34343b)',
      boxShadow: '0 60px 120px rgba(0,0,0,0.65), 0 0 0 1px rgba(255,255,255,0.14)',
    }}
  >
    <div style={{position: 'relative', width: screen.width, height: screen.height, borderRadius: 102, overflow: 'hidden', background: colors.background}}>
      {children}
    </div>
  </div>
);

type Tilt = {x?: number; y?: number; z?: number; scale?: number; dx?: number; dy?: number; origin?: string; children: ReactNode};

export const Tilted = ({x = 0, y = 0, z = 0, scale = 1, dx = 0, dy = 0, origin = '540px 1112px', children}: Tilt) => (
  <div style={{...fill, perspective: 2200}}>
    <div style={{...fill, transformOrigin: origin, transform: `translate(${dx}px, ${dy}px) scale(${scale}) rotateX(${x}deg) rotateY(${y}deg) rotateZ(${z}deg)`}}>
      {children}
    </div>
  </div>
);

export const Ripple = ({frame, at: start, x, y}: {frame: number; at: number; x: number; y: number}) => {
  const t = (frame - start + 6) / 28;
  if (t <= 0 || t >= 1) return null;
  const size = 60 + t * 240;
  return (
    <div
      style={{
        position: 'absolute',
        left: x * screen.scale - size / 2,
        top: y * screen.scale - size / 2,
        width: size,
        height: size,
        borderRadius: '50%',
        border: '5px solid white',
        background: 'rgba(255,255,255,0.18)',
        opacity: 1 - t,
      }}
    />
  );
};

/** A rectangle cut from a capture, for pieces that lift off the screen. */
export const Crop = ({name, x, y, w, h, scale, radius = 0}: {name: string; x: number; y: number; w: number; h: number; scale: number; radius?: number}) => (
  <div style={{width: w * scale, height: h * scale, overflow: 'hidden', position: 'relative', borderRadius: radius * scale}}>
    <Img src={staticFile(`${name}.png`)} style={{position: 'absolute', left: -x * scale, top: -y * scale, width: 1320 * scale, height: 2868 * scale, maxWidth: 'none'}} />
  </div>
);
