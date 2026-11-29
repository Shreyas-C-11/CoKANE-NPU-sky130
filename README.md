# CPU + mac-sentry + CoKANE

This programmable inference chip combines a PicoRV32 RV32I CPU (32 integer registers, ILP32 firmware), a six-bit CoKANE lookup-and-add engine, and [mac-sentry](NPU_Specs.md#independent-protected-mac), a separate signed 8×8 multiply–accumulate peripheral. MAC Sentry protects its accumulator with SECDED and checks arithmetic results with a modulo-7 predictor and bounded retry. The RV32I layout passed the ttsky26e SKY130 block checks at **20 MHz in 5×4 Tiny Tapeout tiles**. Its GDS measures 856.52 × 511.36 µm (**0.4379900672 mm²**).

The CPU schedules layers and transfers model tables and feature maps through external host-backed memory. CoKANE reuses one 64×6-bit LUT, a shared adder and eight 12-bit partial sums, with a single final saturation point. Synthetic and zero-model inference are verified; trained accuracy and physical board operation remain unmeasured.


## Documentation

- **[Complete chip specification](NPU_Specs.md)** — CPU, mac-sentry, CoKANE, block diagram, registers, memory, pins, timing, qualification and submission procedure.
- [Tiny Tapeout datasheet](docs/info.md) — project pinout, boot and testing summary.
- [External-memory host guide](host/README.md) — board setup and stepped-clock bring-up.
- [RV32I physical flow and test reproduction](NPU_Specs.md#rv32i-physical-implementation-for-ttsky26e)
- [RV32I qualification results](evidence/rv32i-ttsky26e.json) and [qualified layout manifest](layout/manifest.json).

## Repository

`src/` contains RTL; `firmware/` contains CPU software; `host/` contains the external memory service. Tests and `scripts/` reproduce validation. `layout/` contains the qualified physical files; `evidence/` binds results to their inputs. `licenses/` and the vendored `tt/` tools retain third-party notices and support tools.

```sh
python3 scripts/verify-submission.py
```

This checks frozen functional sources, host images and qualified physical hashes. See the specification for CAD environment requirements and additional test commands. The ttsky26e submission workflow verifies and imports the exact RV32I GDS, LEF and powered netlist.

Historical RV32E prototype: `cokane-working-prototype-v0.2` (`db530b7`). Its qualified release: `cokane-20mhz-5x4-v0.2` (`0fa8227`). Performance work is preserved separately.
