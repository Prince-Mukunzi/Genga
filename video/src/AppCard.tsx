import {Img, staticFile} from 'remotion';

// Pixel size of the full cards cut from the accounts capture.
const source = {width: 1220, height: 505, radius: 72};
const balance = {x: 40, y: 272, width: 640, height: 112};

type Props = {name: string; width: number; next?: string; roll?: number; sheen?: number; glow?: string};

/** A full account card. With `next`, the balance rolls from one capture to the other. */
export const AppCard = ({name, width, next, roll = 0, sheen, glow}: Props) => {
  const k = width / source.width;
  const image = {position: 'absolute', left: 0, top: 0, width, height: source.height * k, maxWidth: 'none'} as const;

  const strip = (card: string, shift: number) => (
    <div style={{position: 'absolute', left: 0, top: shift, width: balance.width * k, height: balance.height * k, overflow: 'hidden'}}>
      <Img src={staticFile(`full-${card}.png`)} style={{...image, left: -balance.x * k, top: -balance.y * k}} />
    </div>
  );

  return (
    <div
      style={{
        position: 'relative',
        width,
        height: source.height * k,
        borderRadius: source.radius * k,
        overflow: 'hidden',
        boxShadow: `0 ${50 * k}px ${110 * k}px rgba(0,0,0,0.6)${glow ? `, 0 0 ${120 * k}px ${glow}` : ''}`,
      }}
    >
      <Img src={staticFile(`full-${name}.png`)} style={image} />
      {next && roll > 0 ? (
        <div style={{position: 'absolute', left: balance.x * k, top: balance.y * k, width: balance.width * k, height: balance.height * k, overflow: 'hidden'}}>
          {strip(name, -roll * balance.height * k)}
          {strip(next, (1 - roll) * balance.height * k)}
        </div>
      ) : null}
      {sheen !== undefined && sheen > 0 && sheen < 1 ? (
        <div style={{position: 'absolute', inset: 0, background: `linear-gradient(108deg, transparent ${sheen * 160 - 50}%, rgba(255,255,255,0.45) ${sheen * 160 - 30}%, transparent ${sheen * 160 - 10}%)`}} />
      ) : null}
    </div>
  );
};
