# AHK-Direct2D

- 来源 [rawbx/AHK-Direct2D](https://github.com/rawbx/AHK-Direct2D)
- 开源协议 [MIT](LICENSE)
- 版本 [rawbx/AHK-Direct2D@12a6296](https://github.com/rawbx/AHK-Direct2D/tree/12a629676c42316635ec5a7792c9db15cd297a64)

This is a Rabbit-maintained copy of the upstream module. Rabbit may carry local
fixes and does not require the copy to remain synchronized with upstream.

The local `CreateD2DFactory()` hook lets Rabbit share a factory across live
renderers. Standalone `Direct2D` instances still create their own factory.
