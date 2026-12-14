/// <reference types="vite/client" />

declare module 'three/examples/jsm/libs/meshopt_decoder.module.js' {
  export const MeshoptDecoder: {
    ready: Promise<void>;
    supported: boolean;
  };
}
