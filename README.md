<div align="center">

<h1>SensorHub 🌐🤖</h1>

<p><b>Plataforma IoT para interactuar con sensores y actuadores desde Modelos de Lenguaje (LLM) mediante Model Context Protocol (MCP).</b></p>

<p><i>Taller de Proyecto II (2026) — Grupo G4</i></p>

<p>
<a href="https://docs.espressif.com/projects/esp-idf/en/v5.5.6/"><img alt="ESP-IDF v5.5.6" src="https://img.shields.io/badge/ESP--IDF-v5.5.6-E7352C?logo=espressif&logoColor=white"></a>
<a href="https://www.freertos.org/"><img alt="FreeRTOS" src="https://img.shields.io/badge/FreeRTOS-ESP--IDF-6CB33E"></a>
<a href="https://www.emqx.com/"><img alt="EMQX 5.8.0" src="https://img.shields.io/badge/EMQX-5.8.0-6A2CDB"></a>
<a href="https://www.influxdata.com/"><img alt="InfluxDB 2.7" src="https://img.shields.io/badge/InfluxDB-2.7-22ADF6?logo=influxdb&logoColor=white"></a>
<a href="https://modelcontextprotocol.io/specification/2026-07-28"><img alt="MCP 2026-07-28" src="https://img.shields.io/badge/MCP-2026--07--28-111111"></a>
<a href="https://github.com/modelcontextprotocol/python-sdk"><img alt="MCP Python SDK 2.3" src="https://img.shields.io/badge/MCP%20Python%20SDK-2.3-111111"></a>
<a href="https://www.python.org/"><img alt="Python 3.12" src="https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white"></a>
<a href="https://github.com/vllm-project/vllm"><img alt="vLLM 0.33.0" src="https://img.shields.io/badge/vLLM-0.33.0-5C3EE8"></a>
<a href="https://docs.docker.com/compose/"><img alt="Docker Compose v2" src="https://img.shields.io/badge/Docker%20Compose-v2-2496ED?logo=docker&logoColor=white"></a>
<a href="https://tailscale.com/kb/1223/funnel"><img alt="Tailscale Funnel 1.104.4" src="https://img.shields.io/badge/Tailscale%20Funnel-1.104.4-242424?logo=tailscale&logoColor=white"></a>
<a href="https://github.com/tpII/2026-g4-sensorhub/wiki"><img alt="Wiki" src="https://img.shields.io/badge/docs-wiki-0969DA?logo=github&logoColor=white"></a>
</p>

</div>

---

## 📋 Tabla de Contenidos

- [Inicio Rápido](#-inicio-rápido)
- [Descripción del Proyecto](#-descripción-del-proyecto)
- [Arquitectura del Sistema](#-arquitectura-del-sistema)
- [Principios Rectores](#-principios-rectores-de-arquitectura)
- [Tecnologías Principales](#-tecnologías-principales)
- [Contrato de Mensajería MQTT](#-contrato-de-mensajería-mqtt)
- [Servidor MCP y LLM](#-servidor-mcp-y-llm)
- [Obtención del Proyecto](#-obtención-del-proyecto)
- [Documentación y Wiki](#-documentación-y-wiki)

---

## 🚀 Inicio Rápido

> **Requisito:** Docker con Compose v2 ([Docker Engine](https://docs.docker.com/engine/install/) en Linux o [Docker Desktop](https://www.docker.com/products/docker-desktop/) en Windows).
>
> 📘 **Guía de instalación completa** (despliegue solo local o con tailnet, secretos, todas las variables de los `.env`, cuenta de Tailscale, modelo para el chat y flasheo del firmware): [wiki, Inicio rápido](https://github.com/tpII/2026-g4-sensorhub/wiki/Inicio-Rapido).

---

## 📖 Descripción del Proyecto

**SensorHub** es un proyecto experimental que conecta la computación física y el Internet de las Cosas (IoT) con los Modelos de Lenguaje (LLM) y los agentes inteligentes. Los nodos IoT —basados en microcontroladores, sensores y actuadores— intercambian información mediante tópicos MQTT estandarizados. EMQX procesa los mensajes y las reglas del sistema persisten las series temporales y los eventos en InfluxDB.

El servidor **Model Context Protocol (MCP)** ofrece a los asistentes de IA una interfaz estandarizada para consultar la información de los dispositivos y, cuando corresponda, solicitar acciones sobre ellos. Así, el modelo puede interpretar solicitudes en lenguaje natural sin necesitar conocer los detalles internos de MQTT ni de la base de datos.

La arquitectura mantiene desacoplados los dispositivos, el almacenamiento y la interfaz con el LLM: los nodos siguen publicando datos aunque el servidor MCP o el modelo no estén disponibles, y la información histórica permanece en InfluxDB.

---

## 🏛️ Arquitectura del Sistema

El sistema opera bajo un esquema desacoplado de **5 capas**:

```mermaid
flowchart TD
    C1["**Capa 1: Interfaz de Usuario / Agente**<br/>Chat LLM (Claude Desktop, agentes locales, etc.)"]

    C2["**Capa 2: Servidor MCP**<br/>MCPServer, SDK oficial v2 (Python) · Interfaz para consultar datos y solicitar acciones sobre dispositivos"]

    C3["**Capa 3: Persistencia TSDB**<br/>InfluxDB v2 (Series temporales & API Flux)"]

    C4["**Capa 4: Broker de Mensajes & Motor de Reglas**<br/>EMQX 5 (Ingesta stateless y reglas SQL a Line Protocol)"]

    subgraph C5["Capa 5: Nodos de Borde & Simulación"]
        direction LR
        dht["dht<br/>Sensor Clima"]
        pir["pir<br/>Sensor Presencia"]
        sw["switch<br/>Actuador con Feedback"]
        sim["Simuladores MQTT<br/>(Docker)"]
    end

    C1 <-->|"MCP Streamable HTTP"| C2
    C2 -->|"Flux Query"| C3
    C2 -.->|"MQTT Pub/Sub"| C4
    C4 -->|"HTTP Write (Line Protocol ms)"| C3
    C4 <-->|"Tópicos MQTT normalizados"| C5
```

---

## 🧭 Principios Rectores de Arquitectura

El diseño del stack Firmware ↔ MQTT ↔ TSDB se rige por cuatro premisas fundamentales:

1. **Desacoplamiento total de sensores:** Los microcontroladores solo interactúan con tópicos estandarizados en el broker MQTT. Si el servidor MCP o el LLM están apagados, los sensores continúan midiendo y registrando en la base de datos sin afectación alguna.

2. **Fuente Única de Verdad (*Single Source of Truth*):** La identidad y la clase funcional de un dispositivo residen exclusivamente en la estructura del tópico MQTT (`sensorhub/<device_type>/<device_id>/<canal>`). Los cuerpos de mensaje en JSON contienen únicamente la información propia de cada sensor, sin redundar metadatos.

3. **Broker Efímero vs. Persistencia en TSDB:** El broker EMQX no tiene volumen propio: su configuración se genera en cada arranque desde plantillas y puede destruirse o recrearse en frío en cualquier momento sin perder historia (los mensajes retenidos se guardan en el disco del contenedor, así que sobreviven a un reinicio, pero no a una recreación). Toda la persistencia de series temporales, confirmaciones de actuadores y eventos de ciclo de vida recae en **InfluxDB v2**, que sí tiene almacenamiento persistente.

4. **Escalabilidad horizontal:** La arquitectura soporta diferentes *tipos* de dispositivo, cada uno con múltiples instancias identificadas por `device_id`. La estructura de los tópicos refleja esta jerarquía y permite incorporar nuevos tipos de nodo sin modificar el stack de backend.

---

## 🛠️ Tecnologías Principales

| Componente | Tecnología | Rol en la Plataforma |
| :--- | :--- | :--- |
| **Protocolo de IA** | [Model Context Protocol (SDK oficial de Python, v2)](https://modelcontextprotocol.io/) | Servidor MCP en Python que expone herramientas de consulta y control al LLM. Transporte Streamable HTTP. |
| **Broker MQTT** | [EMQX 5](https://www.emqx.io/) | Ingesta de mensajería de alta concurrencia y motor de reglas SQL *stateless* que escribe directamente en InfluxDB. |
| **Base de Datos** | [InfluxDB v2](https://www.influxdata.com/) | Almacenamiento optimizado de métricas y eventos en series temporales con lenguaje de consulta Flux. |
| **Microcontroladores** | [ESP32 (ESP-IDF)](https://www.espressif.com/) | Nodos embebidos en C (FreeRTOS) que leen sensores (DHT, PIR) y controlan actuadores (Switch), publicando telemetría y recibiendo comandos por MQTT según el contrato de mensajería. Un único firmware para los tres tipos, WiFi por provisioning BLE y hora por SNTP. |
| **Virtualización** | Docker & Docker Compose | Despliegue contenerizado de todo el sistema (EMQX, InfluxDB, servidor MCP, túnel, cliente de chat y simuladores) y compilación y flasheo del firmware con la imagen oficial de ESP-IDF. |
| **Exposición a internet** (opcional) | [Tailscale Funnel](https://tailscale.com/kb/1223/funnel) | Publica el servidor MCP y el broker (MQTTS) con certificado válido y sin IP pública, para nodos remotos y agentes con modelos cloud. |

### Model Context Protocol (MCP)

Estándar abierto promovido por Anthropic que define cómo los modelos de lenguaje interactúan con herramientas y datos externos. Provee tres primitivas:

- **Tools:** Funciones ejecutables invocadas por el LLM con parámetros estructurados (JSON Schema). Mecanismo principal de SensorHub.
- **Resources:** Datos de contexto de solo lectura que la aplicación adjunta al contexto del LLM (en SensorHub, `sensorhub://device-types`: el catálogo de tipos de dispositivo).
- **Prompts:** Guías interactivas predefinidas para orientar al usuario.

---

## 📡 Contrato de Mensajería MQTT

### Formato de Tópico Canónico

```
sensorhub/<device_type>/<device_id>/<canal>
```

- `<device_type>`: Clase funcional (`dht`, `pir`, `switch`).
- `<device_id>`: MAC Wi-Fi del ESP32 sin separadores, en minúsculas (ej. `983dae529858`).
- `<canal>`: Tipo de mensaje: `telemetry` (datos de sensado, eventos y acuses de estado emitidos por el nodo), `command` (órdenes remotas a actuadores) y `status` (presencia y ciclo de vida vía LWT, con retención).

---

## 🤖 Servidor MCP y LLM

### SDK oficial de MCP (v2) y Arquitectura Modular (Python)

El servidor MCP está implementado en Python con la clase **`MCPServer`** del SDK oficial de MCP, versión 2 (paquete `mcp`, `from mcp.server.mcpserver import MCPServer`; en la versión 1 esa clase se llamaba `FastMCP`, y no tiene relación con el paquete independiente `fastmcp` de gofastmcp.com), expuesto mediante transporte **Streamable HTTP** en el endpoint `/mcp` (puerto por defecto `8000`). Este diseño permite la comunicación desacoplada y estandarizada con clientes LLM (como Claude Desktop, Claude Code o agentes autónomos), aislando la complejidad de los protocolos IoT (MQTT y Flux/InfluxDB).

La estructura del paquete `MCP/sensorhub_mcp/` y la función de cada módulo están en [Estructura del Repositorio](#estructura-del-repositorio) y en la [wiki 05, sección 3](https://github.com/tpII/2026-g4-sensorhub/wiki/05-Servidor-MCP-y-LLM#3-componentes-de-un-servidor-mcp-en-python-sdk-oficial-v2).

---

### Catálogo de Tools Implementadas

El catálogo de tools (preguntas en lenguaje natural, tool asociada y estrategia de fuente de datos por dispositivo) está en la [wiki 06, sección 3](https://github.com/tpII/2026-g4-sensorhub/wiki/06-Diseno-de-Tools-MCP-por-Dispositivo#3-catálogo-de-preguntas-y-tools-propuestas-por-dispositivo). La definición y el diseño de cada tool se explican en la [wiki 05, sección 3.2](https://github.com/tpII/2026-g4-sensorhub/wiki/05-Servidor-MCP-y-LLM#32-definición-de-tools-tools).

#### Roadmap de Tools por Dispositivo (según Wiki 06)

Ver el detalle en la [wiki 06, sección 3](https://github.com/tpII/2026-g4-sensorhub/wiki/06-Diseno-de-Tools-MCP-por-Dispositivo#3-catálogo-de-preguntas-y-tools-propuestas-por-dispositivo).

---

### Diagrama de red: despliegue con tailnet

Red completa del ecosistema de ejemplo expuesto a internet con Tailscale Funnel: nodos ESP32 en cualquier red, PC servidor con el stack en la red Docker `sensorhub_network`, agentes con modelos cloud y PC con el modelo local en la tailnet. El despliegue solo local y la fuente editable en draw.io están en la [wiki](https://github.com/tpII/2026-g4-sensorhub/wiki#diagramas-de-red-del-ecosistema).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/red-sensorhub-tailnet-dark.png">
  <img alt="Diagrama de red de SensorHub con tailnet: Tailscale Funnel publica el MCP y el broker en sensorhub.tailf54415.ts.net, los nodos se conectan desde cualquier red y los agentes cloud consumen el MCP" src="docs/images/red-sensorhub-tailnet-light.png">
</picture>

---

### Despliegue y Ejecución del Servidor MCP y Stack MQTT

#### 1. Prerrequisitos
El servidor MCP consulta los datos que generan el Stack y los simuladores. Antes de iniciarlo:
```bash
# 1. Levantar EMQX e InfluxDB (con Stack/.env completo, ver Inicio Rápido)
cd Stack && docker compose up -d

# 2. (Opcional) Levantar los simuladores de sensores (con su .env)
cd simuladores-mqtt && docker compose up -d --build
```

#### 2. Opciones de Ejecución

- **Opción A — Python local (recomendado para desarrollo y depuración):**
  ```bash
  cd MCP
  cp .env.example .env        # Completar contraseñas y token; ajustar hosts a localhost si se ejecuta fuera de Docker
  pip install -r requirements.txt
  python -m sensorhub_mcp
  ```

- **Opción B — Contenedor Docker (integrado en la red del Stack):**
  ```bash
  cd MCP
  docker compose up -d --build
  ```
  El servicio se conecta a `sensorhub_network` y resuelve `sensorhub_emqx` e `sensorhub_influxdb` automáticamente.

El servidor quedará disponible en `http://localhost:8000/mcp` y exige en cada pedido el header `Authorization: Bearer <MCP_AUTH_TOKEN>` (ver [`MCP/README.md`](MCP/README.md#autenticación-token-fijo)).

---

### Pruebas y Validación

1. **MCP Inspector (interfaz gráfica para depurar tools):**
   ```bash
   cd MCP
   docker compose up -d mcp-inspector
   ```
   Abrir `http://localhost:6274` en el navegador y conectar a `http://sensorhub_mcp:8000/mcp` (dentro de Docker) o `http://localhost:8000/mcp` (si se usa `npx @modelcontextprotocol/inspector`), cargando el token en *Authentication → Custom Headers* (`Authorization: Bearer <token>`).

2. **Conexión a Clientes LLM Reales (Claude Desktop / Claude Code / Agentes):**
   Agregar el servidor MCP como endpoint remoto por URL (`http://localhost:8000/mcp`, o `http://<ip-pc-servidor>:8000/mcp` desde la LAN agregando la IP a `MCP_ALLOWED_HOSTS`) con el header `Authorization: Bearer <token>`. Por ejemplo, en Claude Code:
   ```bash
   claude mcp add --transport http sensorhub http://localhost:8000/mcp --header "Authorization: Bearer <token>"
   ```

3. **Cliente MCP con chat propio:** [`Stack/cliente-mcp-chat`](Stack/cliente-mcp-chat/README.md) levanta una página de chat (`http://localhost:8080`) que usa el servidor MCP con un modelo local (vLLM) o cloud, y muestra cada mensaje entre el usuario, el modelo y el servidor ([wiki 08](https://github.com/tpII/2026-g4-sensorhub/wiki/08-Agente-Local-y-Flujo-de-una-Consulta)).

4. **Acceso Remoto desde Modelos en la Nube:**
   El proyecto expone el MCP (y el broker, para nodos remotos) con **Tailscale Funnel** desde [`Stack/tunel-local`](Stack/tunel-local/README.md), sin IP pública: el MCP queda en `https://<nodo>.<tailnet>.ts.net/mcp`, que se carga como conector personalizado en el cliente (por ejemplo claude.ai) junto con el header del token. Los pasos, desde la creación de la cuenta, están en la [wiki, Inicio rápido](https://github.com/tpII/2026-g4-sensorhub/wiki/Inicio-Rapido). Para una prueba rápida también sirve otro túnel (por ejemplo `ngrok http 8000`), agregando su dominio a `MCP_ALLOWED_HOSTS` y `MCP_ALLOWED_ORIGINS`.

---

## 🚀 Obtención del Proyecto

```bash
git clone https://github.com/tpII/2026-g4-sensorhub.git
cd 2026-g4-sensorhub
```

### Estructura del Repositorio

```
2026-g4-sensorhub/
├── Firmware/                 # Código ESP32 en C (ESP-IDF + FreeRTOS)
│   ├── sensorHub/            # Proyecto ESP-IDF del nodo SensorHub
│   │   ├── main/             # Código fuente del firmware
│   │   │   ├── main.c        # Orquestador del sistema
│   │   │   ├── app_config.h  # Configuración transversal (MQTT, tópicos, tipo de dispositivo)
│   │   │   ├── secrets.h.example  # Plantilla de la contraseña MQTT (secrets.h no se versiona)
│   │   │   ├── *_mgr.c/.h    # Gestores de sistema, WiFi, provisioning BLE, botón, MQTT, hora (SNTP) y LED
│   │   │   ├── sensor_service.c/.h  # Despachador según CONFIG_DEVICE_TYPE
│   │   │   └── devices/      # Módulos por tipo de dispositivo (dht, pir, switch)
│   │   ├── sdkconfig.defaults  # Opciones de Kconfig fijadas por el proyecto
│   │   └── README.md         # Guía del firmware y catálogo de variables configurables
│   └── utils/                # Docker Compose para compilar, flashear y monitorear el ESP32
├── MCP/                      # Servidor MCP (Python, SDK oficial v2)
│   ├── sensorhub_mcp/        # Paquete modular del servidor
│   │   ├── tools/            # Implementación de tools (climate, pir, switch, status, device_resolution, common)
│   │   ├── resources.py      # Resource sensorhub://device-types
│   │   ├── config.py         # Carga de variables de entorno
│   │   ├── devices.py        # Registro y matching difuso de dispositivos
│   │   ├── influx_client.py  # Consultas Flux y agregaciones a InfluxDB
│   │   ├── mqtt_client.py    # Cliente MQTT: mensajes retenidos y envío de comandos
│   │   ├── auth.py           # Autenticación con token fijo (middleware Bearer)
│   │   ├── mcp_app.py        # MCPServer: lifespan, instrucciones, transporte y seguridad HTTP
│   │   ├── timeutils.py      # Conversión de timestamps ISO 8601 a Flux
│   │   └── main.py           # Entrypoint del servidor
│   ├── devices.csv           # Registro de mapeo (living -> aaaaaaaaaaaa, etc.)
│   ├── docker-compose.yml    # Despliegue de mcp-server y mcp-inspector
│   ├── Dockerfile
│   ├── requirements.txt
│   ├── medir_latencia.py     # Script para medir la latencia de las tools
│   └── README.md             # Guía detallada de uso del componente MCP
├── Stack/                    # Docker Compose de infraestructura
│   ├── docker-compose.yml    # EMQX 5.8 + InfluxDB 2.7
│   ├── broker/               # Plantillas de EMQX (config, ACL y reglas) y entrypoint de arranque en frío
│   ├── influxdb/init/        # Script de arranque en frío: usuario de solo lectura del MCP
│   ├── MQTT.md               # Especificación de tópicos y payloads
│   ├── simuladores-mqtt/     # Simuladores Python de DHT, PIR y Switch
│   ├── cliente-mcp-chat/     # Cliente MCP con página de chat
│   ├── tunel-local/          # Exposición con Tailscale Funnel
│   └── README.md             # Guía de configuración del stack y reglas SQL
├── docs/images/              # Imágenes del README (diagrama de red, versiones clara y oscura)
├── start.ps1                 # Script de inicio rápido para Windows (PowerShell)
├── start.sh                  # Script de inicio rápido para Linux / macOS (bash)
└── README.md                 # Documentación general del proyecto
```

---

## 📚 Documentación y Wiki

| Página | Contenido |
| :--- | :--- |
| 🚀 [Inicio rápido](https://github.com/tpII/2026-g4-sensorhub/wiki/Inicio-Rapido) | Guía de instalación completa: despliegue solo local o con tailnet, `.env`, Tailscale, modelo y firmware |
| 📘 [01. Visión y Arquitectura](https://github.com/tpII/2026-g4-sensorhub/wiki/01-Vision-y-Arquitectura) | Propósito del proyecto, principios rectores y flujos de información |
| 🔧 [02. Tecnologías y Conceptos Clave](https://github.com/tpII/2026-g4-sensorhub/wiki/02-Tecnologias-y-Conceptos-Clave) | MCP, MQTT, EMQX, InfluxDB y ESP-IDF — fundamentos y criterios de selección; tecnologías complementarias |
| 📡 [03. Contrato de Mensajería MQTT](https://github.com/tpII/2026-g4-sensorhub/wiki/03-Contrato-de-Mensajeria-MQTT) | Especificación de tópicos, payloads, QoS y estrategias por dispositivo |
| ⚙️ [04. Infraestructura y Pipeline EMQX-InfluxDB](https://github.com/tpII/2026-g4-sensorhub/wiki/04-Infraestructura-y-Pipeline-EMQX-InfluxDB) | Stack Docker, reglas SQL y representación dual de estados |
| 🤖 [05. Servidor MCP y LLM](https://github.com/tpII/2026-g4-sensorhub/wiki/05-Servidor-MCP-y-LLM) | SDK oficial de MCP (v2), transporte Streamable HTTP, arquitectura y diseño de tools |
| 🧭 [06. Diseño de Tools MCP por Dispositivo](https://github.com/tpII/2026-g4-sensorhub/wiki/06-Diseno-de-Tools-MCP-por-Dispositivo) | Criterios normativos, catálogo por sensor/actuador y resolución en dos pasos |
| 🔌 [07. Firmwares y Dispositivos ESP32](https://github.com/tpII/2026-g4-sensorhub/wiki/07-Firmwares-y-Dispositivos-ESP32) | Arquitectura del firmware, flujo de ejecución, dispositivos (DHT, PIR, Switch) y configuración |
| 💬 [08. Cliente MCP con chat](https://github.com/tpII/2026-g4-sensorhub/wiki/08-Agente-Local-y-Flujo-de-una-Consulta) | Cliente MCP propio con chat web y registro de cada mensaje entre usuario, modelo y servidor |
| 📓 [Bitácora de Avance Semanal](https://github.com/tpII/2026-g4-sensorhub/wiki/Bitacora) | Registro cronológico del progreso del equipo |

---

> *Taller de Proyecto II — Facultad de Ingeniería — 2026*
