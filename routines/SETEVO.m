SETEVO ; Configura la evolucion en ESTE nodo y fija un objetivo de prueba
 S ^CONFIG("evo_provider")="openrouter"
 S ^CONFIG("evo_model")="nvidia/nemotron-3-ultra-550b-a55b:free"
 S ^EVO("objetivo")="cuenta cuantas rutinas hay cargadas en el nodo y guarda el numero en el global MCPG_NRUT"
 W "evo_provider=",^CONFIG("evo_provider")," evo_model=",^CONFIG("evo_model"),!
 W "objetivo fijado",!
 Q
