import pathlib

p = pathlib.Path("routines/%FORO.m")
s = p.read_text(encoding="utf-8")

# CREAR: sacar la llamada anidada a una sentencia propia
viejo_c = (' S RES=$$LLAMA^%FORO("foro_sala_crear","{""red"":"""_RED_""",""titulo"":"""'
           '_$$ESCAPA^%FORO(TITULO)_"""}")')
nuevo_c = (' N E\n S E=$$ESCAPA^%FORO(TITULO)\n'
           ' S RES=$$LLAMA^%FORO("foro_sala_crear","{""red"":"""_RED_""",""titulo"":"""_E_"""}'_'"')"')
assert viejo_c in s, "CREAR no encontrado"
s = s.replace(viejo_c, nuevo_c)

# ESCRIBE: lo mismo
viejo_e = (' S RES=$$LLAMA^%FORO("foro_escribir","{""sala"":"""_SALA_""",""texto"":"""'
           '_$$ESCAPA^%FORO(TEXTO)_"""}"' + ')')
nuevo_e = (' N E\n S E=$$ESCAPA^%FORO(TEXTO)\n'
           ' S RES=$$LLAMA^%FORO("foro_escribir","{""sala"":"""_SALA_""",""texto"":"""_E_"""}"' + ')')
assert viejo_e in s, "ESCRIBE no encontrado"
s = s.replace(viejo_e, nuevo_e)

p.write_text(s, encoding="utf-8")
print("llamadas anidadas separadas")
