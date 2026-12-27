import 'package:hooks/hooks.dart';
import 'package:native_toolchain_rust/native_toolchain_rust.dart';

/// Compiles the Rust engine together with the app.
void main(List<String> args) => build(
  args,
  (input, output) =>
      const RustBuilder(assetName: 'adapters/native_engine.dart')
          .run(input: input, output: output),
);
