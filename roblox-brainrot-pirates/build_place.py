#!/usr/bin/env python3
"""Wraps BrainrotPirates.server.lua into BrainrotPirates.rbxlx (open it in Roblox Studio, press Play)."""
from pathlib import Path

here = Path(__file__).parent
src = (here / "BrainrotPirates.server.lua").read_text(encoding="utf-8")
assert "]]>" not in src, "source would break the CDATA block"
place = f"""<roblox version="4">
  <Item class="ServerScriptService" referent="RBX0">
    <Properties><string name="Name">ServerScriptService</string></Properties>
    <Item class="Script" referent="RBX1">
      <Properties>
        <string name="Name">BrainrotPirates</string>
        <ProtectedString name="Source"><![CDATA[{src}]]></ProtectedString>
      </Properties>
    </Item>
  </Item>
</roblox>
"""
(here / "BrainrotPirates.rbxlx").write_text(place, encoding="utf-8")
print("wrote BrainrotPirates.rbxlx")
