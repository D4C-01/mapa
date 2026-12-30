# Parches .3106 integrados en Home

Los 6 paquetes que enviaste viven en `ThreeOneOSSix/BundledPatches/` y se copian
a la librería del dispositivo en el primer arranque (`seedBundledPatches`).

| Módulo en Home | Archivo | Paquete (nombre interno) | Estado |
| --- | --- | --- | --- |
| Aimdrag | `Aimdrag.3106` | Drag | abierto |
| Cuello | `Cuello.3106` | OB 56 AIM NECK | abierto |
| Pecho | `Pecho.3106` | PECHO | **con contraseña** |
| Aim Head | `Aim Head.3106` | AIM HEAD | abierto |
| Balas Magica | `Bala Magica.3106` | BALA MÁGICA | **con contraseña** |
| Aim Lock | `HOLO.3106` | HOLO.3106 | abierto |

## Cómo funciona el toque

- Tocar un módulo **aplica** su parche sobre Free Fire (`com.dts.freefireth`,
  `Documents/contentcache/Compulsory/ios/gameassetbundles/...`) usando el mismo
  motor de transacciones que la pestaña Funciones (`DevicePatchService`).
- Volver a tocarlo **restaura** el archivo original.
- El interruptor se pinta según el recibo real de la transacción en disco: si la
  escritura falla, sale un aviso y el módulo se queda apagado.
- Los módulos son exclusivos: al activar uno se restaura el que estaba aplicado
  (los cuatro parches de puntería reemplazan el mismo `assetindexer...~3D`).
- Los dos paquetes con contraseña muestran un candado; al tocarlos pide la clave
  y, si es correcta, aplica el parche en ese momento.

## Archivos tocados

- `ThreeOneOSSix/helpers/HomeModulePatchService.swift` (nuevo): empareja módulo
  ↔ paquete, aplica/restaura y lee el estado activo.
- `ThreeOneOSSix/views/FiladelfiaHomeView.swift`: los interruptores de Home
  ahora aplican/restauran de verdad.
- `ThreeOneOSSix/helpers/PatchProjectStore.swift`: desbloquear un paquete que ya
  está en disco (los integrados) solo guarda la clave, sin re-importarlo.
- `ThreeOneOSSix.xcodeproj/project.pbxproj`: registro del archivo nuevo.
- `Localizable.strings` (4 idiomas): clave `home.module.no_patch`.

## Compilar

```bash
xcodebuild -project ThreeOneOSSix.xcodeproj -scheme 3106 -configuration Release \
  -sdk iphoneos CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" -derivedDataPath /tmp/3106-dd build
```
