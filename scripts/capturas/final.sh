#!/bin/bash
printf 'FRAGMENTOS DE LA LISTA DE REGALOS\n  Cometa   -> 3f7a2c\n  Trueno   -> 9b1e04\n  Bailarin -> c2d8f1\n  Rodolfo  -> e07a93\nContrasena (24 caracteres): 3f7a2c9b1e04c2d8f1e07a93\n'
docker exec grinch-atacante openssl enc -d -aes-256-cbc -pbkdf2 -in /opt/lista_regalos.enc -pass pass:3f7a2c9b1e04c2d8f1e07a93
