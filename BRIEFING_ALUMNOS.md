# 🎄🦌 Operación "Salvad la Navidad"

**24 de diciembre, 03:14 de la madrugada.** El **Grinch** ha entrado en los sistemas del Polo
Norte, ha robado la **Lista de Regalos** y la ha **cifrado en 4 trozos**. Si no la recuperáis
antes de que amanezca, ningún niño tendrá regalos.

Sois el **equipo de renos TIC**. Vuestra misión: recuperar los **4 fragmentos** y descifrar la lista.

---

## Vuestro equipo (4 renos, 4 rutas en paralelo)

Repartíos los roles. Cada uno ataca su frente; **al final os necesitáis los 4**.

- 🟢 **Cometa — Web.** Entra por la web de los regalos y llega hasta el buzón del Grinch.
- 🔵 **Trueno — Sistemas.** Toma el control de `santa-srv` escalando de usuario en usuario hasta root.
- 🟡 **Bailarín — Forense.** Investiga qué hizo el Grinch esta noche siguiendo el rastro que dejó.
- 🔴 **Rodolfo — Élite.** La ruta dura: ingeniería inversa, explotación y colarse en la red interna del taller. Que la coja quien más caña quiera.

> **Regla del reno:** en cada ruta **solo teclea su titular**. Los demás pueden mirar y aconsejar
> de palabra, pero no tocar el teclado de otra ruta. Así todos aprendéis vuestra parte.
>
> Podéis "compraros" ayuda entre rutas y pedir **pistas** en el marcador (cuestan puntos).

---

## Cómo empezar

```bash
cd grinch-ctf
./deploy.sh up       # monta el entorno (la primera vez tarda, descarga cosas)
./deploy.sh shell    # entra en vuestra "caja de herramientas"
```

Desde la caja de herramientas, los objetivos se llaman:

| Ruta | Cómo se llega |
|---|---|
| 🟢 Cometa | `http://web-regalos` (o `http://localhost:8080` en el navegador) |
| 🔵 Trueno | `ssh elfo@santa-srv` |
| 🟡 Bailarín | pruebas en `santa-srv:/opt/evidencias` |
| 🔴 Rodolfo | reversear `/opt/trineo` → `ssh rodolfo@trineo-srv` → pivotar al taller |

Registrad vuestro equipo en el **marcador** (os dará el profe la dirección) y id enviando cada
flag `GRINCH{...}` que encontréis. Cada ruta tiene **5 niveles**; el último de cada ruta da un
**FRAGMENTO**.

---

## La puerta final

Cuando tengáis los **4 fragmentos**, juntadlos en orden (**Cometa + Trueno + Bailarín + Rodolfo**)
y descifrad la Lista de Regalos. Las instrucciones están en `/opt/COMO_DESCIFRAR.txt`.

Dentro está la **flag final** y la Navidad, a salvo. 🎁

---

## ⚖️ Una cosa importante

Todo esto es un **laboratorio aislado**. Estas técnicas, usadas fuera de aquí sin permiso por
escrito, **son delito**. Aquí las aprendéis para saber **defender** sistemas de verdad. En la
puesta en común al final, cada equipo explica **cómo se habría evitado** cada fallo. Felices fiestas. 🎄
