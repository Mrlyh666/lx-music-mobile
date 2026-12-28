// pako 无官方类型声明，补充最小使用面
declare module 'pako' {
  export function gzip(data: string | Uint8Array, options?: { to?: string }): Uint8Array
  export function ungzip(data: Uint8Array | string, options?: { to?: string }): Uint8Array
  export function inflate(data: Uint8Array, options?: { to?: string }): Uint8Array
  export function deflate(data: Uint8Array, options?: { to?: string }): Uint8Array
  export function deflateRaw(data: Uint8Array, options?: { to?: string }): Uint8Array
  export function inflateRaw(data: Uint8Array, options?: { to?: string }): Uint8Array
}
