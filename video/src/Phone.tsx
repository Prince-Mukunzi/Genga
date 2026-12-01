import {Img, OffthreadVideo, Sequence, staticFile} from 'remotion';
import {beat, card, colors, screen} from './theme';

export const slots = [1015, 1555, 2095];

const bezel = 16;

type Props = {frame: number; emptied: number};

const fill = {position: 'absolute', inset: 0, width: '100%', height: '100%'} as const;

export const Phone = ({frame, emptied}: Props) => (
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
      {frame < beat.unfold ? <Img src={staticFile('closed.png')} style={fill} /> : null}
      <Sequence from={beat.unfold} durationInFrames={65} layout="none">
        <OffthreadVideo src={staticFile('open.mp4')} muted style={fill} />
      </Sequence>
      {frame >= beat.unfold + 65 ? <Img src={staticFile('open.png')} style={fill} /> : null}
      <div style={{...fill, background: colors.background, opacity: emptied * 0.55}} />
      {emptied > 0
        ? slots.map((y) => (
            <div
              key={y}
              style={{
                position: 'absolute',
                left: (card.left - 3) * screen.scale,
                top: (y - 3) * screen.scale,
                width: (card.width + 6) * screen.scale,
                height: (card.height + 6) * screen.scale,
                borderRadius: card.radius * screen.scale,
                background: '#08080a',
                boxShadow: 'inset 0 2px 14px rgba(0,0,0,0.8), 0 0 0 1px rgba(255,255,255,0.07)',
              }}
            />
          ))
        : null}
      <TapRipple frame={frame} />
    </div>
  </div>
);

const TapRipple = ({frame}: {frame: number}) => {
  const t = (frame - beat.tap + 8) / 34;
  if (t <= 0 || t >= 1) return null;
  const size = 60 + t * 260;
  return (
    <div
      style={{
        position: 'absolute',
        left: 660 * screen.scale - size / 2,
        top: 1005 * screen.scale - size / 2,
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
