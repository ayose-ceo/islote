#!/usr/bin/env python3
"""Crea fuente.json, el archivo con el que SideStore encuentra Islote y sus versiones nuevas.

    python3 herramientas/publicar.py Islote.ipa usuario/repositorio v0.1.1 fuente.json
"""
import json, plistlib, sys, zipfile
from datetime import date
from pathlib import Path

ipa, repo, etiqueta, destino = sys.argv[1:]
with zipfile.ZipFile(ipa) as z:
    info = plistlib.loads(z.read("Payload/Islote.app/Info.plist"))
    widget = plistlib.loads(z.read("Payload/Islote.app/PlugIns/IsloteWidget.appex/Info.plist"))
    nombres = set(z.namelist())

# Si falta algo de esto, la app se instala pero la isla no funciona: mejor no publicarla.
assert info.get("NSSupportsLiveActivities") is True, "la app no declara actividades en directo"
assert widget["CFBundleIdentifier"].startswith(info["CFBundleIdentifier"] + "."), "identificador del widget"
for archivo in ["escenas.json", *widget["UIAppFonts"]]:
    assert f"Payload/Islote.app/PlugIns/IsloteWidget.appex/{archivo}" in nombres, f"falta {archivo} en el widget"

icono = f"https://raw.githubusercontent.com/{repo}/main/ios/Islote/Assets.xcassets/AppIcon.appiconset/icono.png"
fuente = {
    "name": "Islote", "subtitle": "Mascotas de píxeles para la isla dinámica", "iconURL": icono,
    "website": f"https://github.com/{repo}", "tintColor": "#F59B45",
    "apps": [{
        "name": "Islote", "bundleIdentifier": info["CFBundleIdentifier"], "developerName": repo.split("/")[0],
        "subtitle": "Mascotas de píxeles para la isla dinámica",
        "localizedDescription": "Elige una mascota y corretea por la isla de tu iPhone. Al instalarla, conserva las extensiones: sin ellas no sale en la isla.",
        "iconURL": icono, "tintColor": "#F59B45",
        "versions": [{
            "version": info["CFBundleShortVersionString"], "buildVersion": info["CFBundleVersion"], "date": date.today().isoformat(),
            "downloadURL": f"https://github.com/{repo}/releases/download/{etiqueta}/Islote.ipa",
            "size": Path(ipa).stat().st_size, "minOSVersion": info["MinimumOSVersion"],
        }],
        "appPermissions": {"entitlements": [], "privacy": {}},
    }],
    "news": [],
}
Path(destino).write_text(json.dumps(fuente, ensure_ascii=False, indent=2), encoding="utf-8")
print("Fuente creada:", fuente["apps"][0]["versions"][0]["version"])
