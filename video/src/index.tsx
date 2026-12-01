import {Composition, registerRoot} from 'remotion';
import {Reel, reelLength} from './Reel';

const Root = () => <Composition id="Reel" component={Reel} durationInFrames={reelLength} fps={60} width={1080} height={1920} />;

registerRoot(Root);
