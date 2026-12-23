<p align="center"><img src="docs/banner.png" alt="FluxScript" width="640"></p>

# FluxScript

Addon de HScript por **joaquinalonso**, exclusivo para el uso de FNF. Ya anda en Psych Engine 1.0, P-Slice Engine y sus forks, y se piensa expandir a muchos más.

FluxScript es el HScript de Psych Engine 1.0 ([hscript-iris](https://github.com/crowplexus/hscript-iris)) con cosas extra para hacer mods más rápido. Un `.hx` de Psych funciona igual en FluxScript, y todo lo nuevo es opcional.

Los scripts son archivos `.flux` (y `.fluxg` para los scripts globales). **FluxScript X**, la versión expandida con clases y lo de RuleScript y SScript, usa `.fluxx` (y `.fluxgx` para los globales): ver [FluxScript X](#fluxscript-x-fluxx-y-fluxgx).

| Engine | Estado |
|---|---|
| [Flux Engine](https://github.com/darnellpsych-funkin/FNF-FluxEngine) | Viene incluido: canciones, escenarios, personajes, eventos, menús y scripts globales |
| [Flux Slice Engine](https://github.com/darnellpsych-funkin/Flux-Slice-Engine) | Viene incluido: canciones, escenarios, personajes, eventos, menús y scripts globales |
| [basegame Flux Slice Engine](https://github.com/darnellpsych-funkin/basegame-Flux-Slice-Engine) (el juego base de FNF) | Viene incluido: los scripts de los mods de Psych Engine |
| Psych Engine 1.0.4 | Se puede agregar (ver [Agregarlo a un engine](#agregarlo-a-un-engine)) |
| P-Slice Engine 3.4 | Se puede agregar, con `PSLICE` (ver [Agregarlo a un engine](#agregarlo-a-un-engine)) |

## Lo nuevo

### Clases sin `import`

Cualquier clase del juego se usa directo. Si un nombre que empieza con mayúscula no existe, FluxScript busca una clase con ese nombre en Flixel, OpenFL, Haxe y los paquetes de Psych (`backend`, `objects`, `states`, `substates`, `psychlua`...).

```haxe
var fondo = new FlxBackdrop(Paths.image('menuDesat'));
var icono = new HealthIcon('bf');
```

El `import` sigue funcionando igual, y uno de algo que no existe ya no corta el script: avisa y sigue.

### Los campos del juego directo

Los campos del estado del juego (el PlayState o el menú) se leen y se cambian sin `game.`:

```haxe
health = 2;
songScore += 100;
boyfriend.visible = false;
camHUD.alpha = 0.5;
```

Si el engine ya le dio al script una variable con ese nombre (como `curBeat`, `combo` o `misses` en Psych), se usa la variable. Para cambiar el valor del juego en esos casos, usa `game.` (`game.combo = 0`).

### Textos con variables

En las comillas simples, `$nombre` y `${expresión}` se reemplazan por su valor (como en Haxe). `$$` es un `$`. Las comillas dobles no cambian.

```haxe
texto.text = 'Beat $curBeat - vida ${Math.round(health * 50)}%';
```

### Varias funciones para el mismo evento: `on` y `off`

```haxe
on('beatHit', function() fondo.color = color('#FF66CC'));
on('beatHit', function() texto.text = 'Beat $curBeat');

function onBeatHit() { /* también se llama, como siempre */ }

off('beatHit'); // las quita todas (o off('beatHit', función) para una sola)
```

`'beatHit'` y `'onBeatHit'` son lo mismo. Si el script también tiene la función, se llaman todas.

### `shared`: datos que duran toda la partida

Lo comparten todos los FluxScript, y no se borra al cambiar de canción o de menú:

```haxe
shared.canciones = (shared.canciones ?? 0) + 1;
```

### `wait`, `every` y `color`

```haxe
wait(1.5, function() texto.visible = false);   // una vez, en 1.5 segundos
every(1, function() {                           // cada segundo...
	segundos++;
	return segundos < 10;                       // ...hasta que devuelva false
});
var rosa = color('#FF3EA5');                   // o color(0xFFFF3EA5), o FlxColor.PINK
```

`wait` y `every` devuelven el `FlxTimer` (se puede cancelar con `.cancel()`).

### `task.wait`: esperar en medio de una función (como en Luau)

`task.wait(segundos)` como una línea sola dentro de una función espera ahí mismo, sin timers ni funciones adentro de funciones:

```haxe
function onSongStart() {
	for (n in [3, 2, 1]) {
		texto.text = '$n';
		task.wait(0.5);
	}
	texto.text = '¡Ya!';
	var pasaron = task.wait(1); // devuelve los segundos que esperó
	texto.text = '';
}
```

Funciona en el cuerpo de la función y dentro de `if`/`else`, `switch`, `while`, `do`-`while` y `for` (con `break` y `continue`). `wait(segundos)` con un solo argumento es lo mismo, y `task.wait()` espera un frame. Las esperas se pausan con el juego, como los timers de Psych.

Las tareas, como en Luau:

```haxe
var luces = task.spawn(function() {   // corre ya, y sigue sola
	while (true) {
		camGame.zoom += 0.03;
		task.wait(Conductor.crochet / 1000);
	}
});
task.delay(2, function(a, b) trace(a + b), 1, 2); // en 2 segundos, con argumentos
task.defer(function() trace('el próximo frame'));
task.cancel(luces); // o luces.cancel(): ya no sigue
```

No se puede: `task.wait` dentro de una expresión (`trace(task.wait(1))`), dentro de `try`/`catch` o fuera de una función (avisa con la línea). Ojo: una función vuelve en su primer `task.wait`, así que si otra función la llamó, esa sigue sin esperar (para eso está `task.spawn`).

### `require`: módulos

```haxe
var cuenta = require('modules/cuenta'); // modules/cuenta.flux (o .hx)
trace(cuenta.numeros(3));
```

El módulo se ejecuta una sola vez y todos los que lo piden reciben lo mismo. Exporta sus funciones y las variables sin `var` (con `var` son privadas), o lo que devuelva con `return {...}`. Se busca al lado del script y en los mods, y se vuelve a cargar en cada estado (menú o canción).

También: `importScript('archivo')` ejecuta otro `.flux` dentro de este (comparten todo), y `loadstring(código)` devuelve una función que ejecuta ese código.

### Más de Lua y Luau

- `print(a, b...)` y `warn(...)`: un mensaje y un aviso.
- `typeof(valor)`: `'Int'`, `'Float'`, `'String'`, `'Bool'`, `'Array'`, `'Function'`, `'Object'`, `'null'` o la clase (`'FlxSprite'`).
- `tostring(v)`, `tonumber('12')` (también `'0x1F'` y `tonumber('ff', 16)`; `null` si no es un número).
- `pcall(función, args...)` devuelve `[true, resultado]` o `[false, error]`; `xpcall(función, alFallar, args...)`; `error('mensaje')` y `assert(valor, 'mensaje')`.
- `math`: `clamp`, `round`, `sign`, `lerp`, `map`, `floor`, `ceil`, `abs`, `sqrt`, `min`, `max`, `pow`, `random()` (`math.random(1, 6)` como en Lua), `pi`, `huge`...
- `os.time()`, `os.clock()`, `os.date('%H:%M')` (u `os.date('*t')`) y `tick()`.
- `fileExists`, `readFile`, `parseJson` y `toJson`.

### La API de Lua de Psych

Las funciones de los `.lua` de Psych están con los mismos nombres y argumentos, así un script de Lua se pasa a FluxScript casi copiando:

- **Propiedades**: `getProperty`, `setProperty`, `getPropertyFromClass`, `setPropertyFromClass`, `getPropertyFromGroup`, `setPropertyFromGroup`, `callMethod`, `callMethodFromClass`, `getObjectOrder`, `setObjectOrder`, `createInstance`, `addInstance`, `instanceArg`.
- **Sprites**: `makeLuaSprite`, `makeAnimatedLuaSprite`, `makeGraphic`, `loadGraphic`, `loadFrames`, `loadMultipleFrames`, `addLuaSprite`, `removeLuaSprite`, `luaSpriteExists`, `addAnimationByPrefix`, `addAnimationByIndices`, `addAnimationByIndicesLoop`, `addAnimation`, `playAnim`, `addOffset`, `scaleObject`, `setGraphicSize`, `updateHitbox`, `setScrollFactor`, `setObjectCamera`, `setBlendMode`, `screenCenter`, `objectsOverlap`, `getPixelColor`, `getMidpointX`/`Y`, `getGraphicMidpointX`/`Y`, `getScreenPositionX`/`Y`, y los de Animate: `makeFlxAnimateSprite`, `loadAnimateAtlas`, `addAnimationBySymbol`, `addAnimationBySymbolIndices`.
- **Grupos**: `addToGroup`, `removeFromGroup`, `updateHitboxFromGroup`.
- **Textos**: `makeLuaText`, `addLuaText`, `removeLuaText`, `luaTextExists`, `setTextString`, `getTextString`, `setTextSize`, `getTextSize`, `setTextWidth`, `getTextWidth`, `setTextHeight`, `setTextAutoSize`, `setTextColor`, `setTextFont`, `getTextFont`, `setTextItalic`, `setTextBorder`, `setTextAlignment`.
- **Tweens y timers**: `doTweenX`/`Y`/`Angle`/`Alpha`/`Zoom`/`Color`, `startTween`, `cancelTween`, `noteTweenX`/`Y`/`Angle`/`Alpha`/`Direction`, `runTimer`, `cancelTimer`.
- **Sonido**: `playSound`, `playMusic`, `stopSound`, `pauseSound`, `resumeSound`, `soundFadeIn`/`Out`, `soundFadeCancel`, `setSoundVolume`, `getSoundVolume`, `setSoundTime`, `getSoundTime`, `setSoundPitch`, `getSoundPitch`, `luaSoundExists`, `precacheImage`/`Sound`/`Music`.
- **Cámaras**: `getCamera`, `cameraShake`, `cameraFlash`, `cameraFade`, `cameraSetTarget`, `setCameraScroll`, `addCameraScroll`, `getCameraScrollX`/`Y`, `setCameraFollowPoint`, `addCameraFollowPoint`, `getCameraFollowX`/`Y`.
- **Canción**: `characterPlayAnim`, `characterDance`, `addCharacterToList`, `getCharacterX`/`Y`, `setCharacterX`/`Y`, `startCountdown`, `endSong`, `restartSong`, `exitSong`, `loadSong`, `startDialogue`, `startVideo`, `getSongPosition`, `addScore`/`addMisses`/`addHits`, `setScore`/`setMisses`/`setHits`, `setHealth`, `addHealth`, `getHealth`, `setRatingPercent`/`Name`/`FC`, `updateScoreText`, `setHealthBarColors`, `setTimeBarColors`, `triggerEvent`, `openCustomSubstate`, `closeCustomSubstate`, `insertToCustomSubstate`.
- **Mouse y mandos**: `getMouseX`/`Y`, `mouseClicked`, `mousePressed`, `mouseReleased`, `anyGamepadJustPressed`/`Pressed`/`Released`, `gamepadJustPressed`/`Pressed`/`Released`, `gamepadAnalogX`/`Y`, y los del teclado (`keyboardJustPressed`, `keyJustPressed`...).
- **Datos guardados**: `initSaveData`, `getDataFromSave`, `setDataFromSave`, `flushSaveData`, `eraseSaveData`.
- **Archivos y textos**: `checkFileExists`, `getTextFromFile`, `saveFile`, `deleteFile`, `directoryFileList`, `stringStartsWith`, `stringEndsWith`, `stringSplit`, `stringTrim`.
- **Shaders**: `initLuaShader`, `setSpriteShader`, `removeSpriteShader`, `getShaderBool`/`Int`/`Float` (y sus `Array`), `setShaderBool`/`Int`/`Float` (y sus `Array`), `setShaderSampler2D`.
- **Otros scripts**: `callOnScripts`, `callOnLuas`, `callOnHScript`, `setOnScripts`, `setOnLuas`, `setOnHScript`, `addLuaScript`, `removeLuaScript`, `addHScript`, `removeHScript`, `isRunning`, `getRunningScripts`, `callScript`, `createGlobalCallback` (una función de FluxScript que pueden llamar los `.lua`), `addHaxeLibrary`, `runHaxeCode`, `runHaxeFunction`.
- **Otras**: `getColorFromHex`, `getColorFromName`, `getColorFromString`, `getRandomInt`, `getRandomFloat`, `getRandomBool`, `close`, las viejas (`objectPlayAnimation`, `luaSpriteMakeGraphic`, `scaleLuaSprite`, `musicFadeIn`...), y lo mismo que tiene un `.hx` de Psych (`game`, `setVar`/`getVar`/`removeVar`, `debugPrint`, `getModSetting`, `Function_Stop`, `FlxAnimate`, `Alphabet`...).

Diferencias con Lua, porque FluxScript sí puede guardar objetos:

- Donde va un tag también se puede pasar el objeto: `scaleObject(miSprite, 2, 2)`.
- `makeLuaSprite` y `makeLuaText` devuelven el objeto.
- `onTweenCompleted`, `onTimerCompleted` y `onSoundFinished` se llaman en el script que creó el tween, el timer o el sonido.
- `playSound(nombre, volumen, función)` también sirve con una función para cuando termina.

Los tags son los mismos que usan los `.lua` (`setVar`/`getVar`), así que un `.lua` y un `.flux` pueden usar los mismos sprites.

### El preset de los `.hxs`

Las ayudas cortas de los `.hxs` de Flux Engine también están en todos lados: `makeSprite(x, y, 'imagen')`, `makeAnimatedSprite(x, y, 'atlas')`, `makeText(x, y, ancho, 'texto', 24)`, `addAnim(sprite, 'idle', 'prefijo', 24, true)`, `tween(obj, {alpha: 0}, 1, 'quadOut', alTerminar)`, `tweenColor`, `cancelTweens`, `timer(1.5, función, vueltas)`, `lerp`, `clamp`, `randomInt`/`Float`/`Bool`, `switchState('MainMenuState')`, `resetState()` y el mouse (`mouseX()`, `mouseY()`, `mouseOverlaps(sprite)`...). Si el engine ya tiene las suyas, se usan las del engine.

### Las palancas del control

Las palancas y los gatillos del control, con los mismos nombres y valores que en [MultiSlice](https://github.com/MultiSliceCrew/MultiSlice) y en Flux Engine:

```haxe
var palanca = getStick();          // {x, y}, de -1 a 1 (abajo y derecha positivos)
var otra = getStick('right');      // la palanca derecha (también getStick(false))
var fuerza = getStickStrength();   // de 0 a 1
var angulo = getStickAngle();      // en grados: 0 es la derecha y 90 arriba; -1 en el centro
var gatillo = getTrigger('right'); // de 0 a 1
```

La palanca se lee con una **zona muerta redonda**: hasta el 25% da 0 (así un control gastado no mueve nada solo), y desde ahí crece hasta 1 al 95%, sin saltos. El último parámetro (opcional) es el número del control; sin él, el último que se usó. En un `.lua`, `getStick` devuelve una lista (`palanca[1]` es la x); en FluxScript, `palanca.x` y `palanca.y`. Si el engine ya tiene las suyas, se usan las del engine (en Flux Engine, con su opción de zona muerta). Ejemplo: [`scripts/palancas.flux`](examples/scripts/palancas.flux).

### Otros

- `importCode(código)`: ejecuta más código en el mismo script (comparten variables y funciones).
- `#if FLUXSCRIPT ... #end`, y `FLUXSCRIPT_VERSION` con la versión.
- `for (x in lista)` con una lista `null` no hace nada (en vez de cortar el script).
- `this` es el script: `this.close()` lo apaga.
- `scriptName` es la ruta del archivo, y `trace(...)` muestra el nombre del script y la línea.
- `FlxColor`, `FlxPoint`, `FlxAxes`, `FlxTextAlign`, `FlxTweenType` y `BlendMode` funcionan aunque en Haxe sean abstracts.
- Los errores dicen el archivo y la línea, y un error dentro de una función no apaga el script.
- Arreglos del HScript de Psych: `i++` y `i--` sobre una variable local ya cambian el valor (antes la dejaban igual, y un `while (i < 10) { ...; i++; }` no terminaba nunca), y un error atrapado con `pcall` o en un callback no le rompe las variables a la función que se estaba ejecutando.

## FluxScript X: `.fluxx` y `.fluxgx`

FluxScript X es FluxScript expandido: tiene todo lo de arriba y además lo de [RuleScript](https://github.com/Kriptel/RuleScript) y SScript, como las clases en el script. Los archivos son `.fluxx`, y `.fluxgx` es su versión global (como `.fluxg`). Un `.flux` sigue igual que siempre.

### Clases

```haxe
class Estrella extends FlxSprite
{
	public static var cuantas:Int = 0;
	public var vida(default, set):Int = 3;

	public function new(x:Float, y:Float)
	{
		super(x, y);
		makeGraphic(16, 16, FlxColor.YELLOW);
		cuantas++;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		angle += 120 * elapsed;
	}

	function set_vida(valor:Int):Int
	{
		if (valor <= 0) kill();
		return vida = valor;
	}
}

class EstrellaRapida extends Estrella
{
	override function update(elapsed:Float)
	{
		super.update(elapsed);
		angle += 360 * elapsed;
	}
}

add(new EstrellaRapida(100, 100)); // es un FlxSprite de verdad
```

- Una clase hereda de otra del script o de una clase real. Con una clase real, `new` devuelve el objeto real (se puede `add`), y con `FlxBasic`, `FlxObject`, `FlxSprite`, `FlxText`, `FlxSpriteGroup`, `FlxGroup` y `FlxSubState` el juego llama a los métodos del script: `update`, `draw`, `destroy`, `kill`, `revive` (y `create` y `close` en los substates).
- Variables, `static`, propiedades `var x(get, set)` (también `never`/`null`), `super(...)`, `super.metodo()`, `override`, `this`, `toString()`, `abstract class` y `abstract function`, `final class`, `public`/`private`/`inline`/`dynamic`.
- Los métodos ven las variables de afuera de la clase, las funciones de adentro de un método siguen teniendo su `this` aunque se llamen después (`on`, `task.delay`, timers), y `task.wait` funciona dentro de los métodos.
- Una clase se puede usar antes de la línea donde está escrita.
- `import enemigos.Jefe;` carga la clase `Jefe` de `enemigos/Jefe.fluxx` (como los paquetes de RuleScript). `require('enemigos/Jefe')` también la trae: `new modulo.Jefe()`.
- `interface` se lee y no hace nada.
- Con una clase real que no es de Flixel, el script usa sus propios métodos, pero el juego llama a los de la clase real (FluxScript avisa cuando pasa).

### Lo de RuleScript y SScript

- `valor is Tipo`, `cast(valor, Tipo)` (error si no es de ese tipo), `cast valor` y `untyped valor`.
- Valores por defecto y el resto de los argumentos: `function f(a, b = 2, ...resto)`. Una lista como argumentos: `f(...lista)`, `new Clase(...lista)` y `[...a, ...b]`.
- `for (clave => valor in mapa)` (también con listas, `índice => valor`, y con objetos).
- Propiedades fuera de las clases: `var vida(get, set):Float;` con `get_vida` y `set_vida`.
- `import haxe.ds.StringMap in Mapa;` (además de `as`) e `import Reflect.getProperty;` (un campo `static`).
- El paquete completo sin `import`: `flixel.util.FlxColor.RED`, `new flixel.FlxSprite()`, `x is flixel.text.FlxText`.
- Los tipos se revisan, como en SScript: `var n:Int = 1.5;` es un error (también en las variables de las clases). Los tipos que no se conocen y los abstracts (`FlxColor`, `FlxPoint`...) no se revisan.
- `Int`, `Float`, `Bool`, `String`, `Array` y `Dynamic` se pueden usar como valores (`Std.isOfType(x, Int)`), y `Std.isOfType` también funciona con las clases del script.
- `#if FLUXSCRIPT_X ... #end`.

Ejemplos: [`scripts/clases.fluxx`](examples/scripts/clases.fluxx), el módulo [`modules/Marcador.fluxx`](examples/modules/Marcador.fluxx) y el global [`scripts/global/tiempo.fluxgx`](examples/scripts/global/tiempo.fluxgx).

## En Flux Engine y Flux Slice Engine

Flux Slice Engine (el fork de P-Slice) trae lo mismo; sus menús se llaman como los de P-Slice (`TitleState`, `MainMenuState`, `StoryMenuState`, `OptionsState`...). Además, en Flux Slice los substates también pueden tener script con `states/<Substate>.flux`: `FreeplayState` (en P-Slice el freeplay es un substate encima de `MainMenuState`), `PauseSubState`, `GameOverSubstate`... Ahí `game`, `add()` y `getProperty` son del substate.

- **Canciones**: `mods/TuMod/scripts/` (todas las canciones), `data/<canción>/`, `stages/`, `characters/`, `custom_notetypes/` y `custom_events/`, igual que los `.hx`. Reciben los mismos callbacks (`onCreate`, `onCreatePost`, `onUpdate`, `onBeatHit`, `goodNoteHit`, `onEvent`...).
- **Menús**: `mods/TuMod/states/MainMenuState.flux` (o el menú que sea). `switchState('MiMenu')` abre `states/MiMenu.flux` como un menú propio.
- **Globales**: un `.fluxg` en `mods/TuMod/scripts/`, o un `.flux` en `mods/TuMod/scripts/global/`. Corren siempre, en todos los menús y canciones, sin reiniciarse.
- Además tienen todo el preset de los `.hxs` de Flux (`makeText`, `makeSprite`, `tween`, `timer`, `switchState`, `importScript`...), también en los módulos de `require`.
- En los scripts globales, los `task.wait` y `task.delay` siguen aunque cambie el menú o la canción.
- Desde Lua: `runFluxScript(código, ?función, ?argumentos)`, `addFluxScript('scripts/algo.flux')` y `runFluxFunction('fluxscript', función, argumentos)`.
- FluxScript X: los `.fluxx` van en los mismos lugares que los `.flux`, y los `.fluxgx` son los globales (en `mods/TuMod/scripts/`). Desde Lua: `runFluxScriptX(código, ?función, ?argumentos)` y `runFluxFunction('fluxscriptx', ...)`.

## Ejemplos

En [`examples/`](examples) (para Flux Engine):

- [`scripts/ejemplo.flux`](examples/scripts/ejemplo.flux): lo nuevo de FluxScript en una canción.
- [`scripts/estilo-lua.flux`](examples/scripts/estilo-lua.flux): la API de Lua de Psych.
- [`scripts/estilo-luau.flux`](examples/scripts/estilo-luau.flux): lo de Luau (`task.wait`, `task.spawn`, `require`, `pcall`...), con el módulo [`modules/cuenta.flux`](examples/modules/cuenta.flux).
- [`scripts/global/contador.flux`](examples/scripts/global/contador.flux): un script global.
- [`states/MainMenuState.flux`](examples/states/MainMenuState.flux): un script del menú principal.
- [`scripts/clases.fluxx`](examples/scripts/clases.fluxx): FluxScript X (clases que heredan de FlxSprite y de otras clases, `is`, `...resto`, `for (k => v in mapa)`), con la clase del módulo [`modules/Marcador.fluxx`](examples/modules/Marcador.fluxx).
- [`scripts/global/tiempo.fluxgx`](examples/scripts/global/tiempo.fluxgx): un FluxScript X global con una clase que hereda de FlxText.
- [`scripts/palancas.flux`](examples/scripts/palancas.flux): un cuadrado que se mueve con la palanca del control, crece con el gatillo y apunta con la otra palanca.

## Agregarlo a un engine

Necesita `hscript-iris` (Psych 1.0 ya lo trae) y Flixel. `fluxscript.psych.FluxPsych` está hecho para Psych Engine 1.0.4. Con `-D hscriptPos` (Psych ya lo tiene) los errores dicen la línea.

En **P-Slice Engine** agrega `<define name="PSLICE" />` en `Project.xml`: así FluxPsych usa los menús de P-Slice (`mikolka.vslice.ui`), su `DialogueBoxPsych` y su `ErrorHandledRuntimeShader`, y sus paquetes de `mikolka` se pueden usar sin `import`. Flux Slice Engine ya lo hace con su define `FLUX_SLICE`.

1. Copia `src/fluxscript` a la carpeta `source/` del engine (así lo hace Flux Engine), o instálalo con `haxelib git fluxscript https://github.com/darnellpsych-funkin/FluxScript` y agrega `<haxelib name="fluxscript" />` en `Project.xml`.
2. Crea los scripts y llama sus funciones:

```haxe
import fluxscript.FluxScript;
import fluxscript.psych.FluxPsych;

var script:FluxScript = FluxScript.fromFile('mods/MiMod/scripts/hola.flux', FlxG.state);
script.modFolder = 'MiMod';
FluxPsych.apply(script); // Psych 1.0 y sus forks (en otros engines: fluxscript.FluxFlixel.apply)
if (script.execute())
	script.call('onCreate');

// en cada callback del juego
script.call('onUpdate', [elapsed]);
if (script.call('onPause') == LuaUtils.Function_Stop) { /* ... */ }

// al salir
script.destroy();
```

Más cosas para el engine:

- `script.exists('onUpdate')`, `script.set('nombre', valor)`, `script.get('nombre')` y `script.parent = nuevoEstado`.
- `script.onError` / `script.onWarning` (o `FluxScript.defaultErrorHandler` / `defaultWarningHandler` para todos): dónde mostrar los errores y avisos.
- `script.onClose`: se llama cuando el script hace `close()`.
- `FluxScript.defines.set('MI_ENGINE', true)`: para `#if MI_ENGINE` en los scripts.
- `FluxClasses.addPackage('mi.paquete.')` y `FluxClasses.alias('Nombre', valor)`: más clases para usar sin `import`.
- `FluxClasses.resolver`: el equivalente de los `import` de otros engines (por ejemplo `funkin.game.PlayState` de Codename).
- `FluxFields`: si los objetos de tu engine tienen otros nombres que en Psych, acá va la traducción: `FluxFields.getter` y `setter` para los campos (`boyfriend.curCharacter`, `health = 2`), `parentFields` para los que se usan directo y `creator` para `new` (así lo hace basegame Flux Slice Engine sobre el juego base).
- `FluxGamepad.reader`: cómo lee el engine las palancas (`getStick` y las demás la usan), si ya tiene su lectura; si no, `FluxGamepad.deadZone` es la zona muerta (0.25).
- `FluxScript.checkSyntax(código, nombre)`: revisa el código sin ejecutarlo (null si está bien, o el error).
- `script.persistent = true` para los scripts globales: sus `task.wait` siguen al cambiar de estado y sus módulos no se borran.
- `script.onPrint` (o `FluxScript.defaultPrintHandler`): dónde van los `print`.
- `FluxScript.findFile` y `FluxScript.readFile`: cómo se buscan y leen los archivos de `require`, `importScript`, `fileExists` y `readFile` (FluxPsych ya busca en los mods de Psych).
- `script.usePreset('MiEngine', función)`: lo que se le pone al script queda anotado y se les pone también a sus módulos de `require`. `FluxLib.clearModules()` los vuelve a cargar (FluxFlixel lo hace al cambiar de estado).
- Sin Flixel, `FluxTasks.update(segundos)` en cada frame hace andar los `task.wait` (con FluxFlixel se usan los FlxTimer).
- FluxScript X: un archivo `.fluxx` o `.fluxgx` es expandido solo (`FluxScript.isExpandedFile`), o `new FluxScript(código, nombre, padre, true)`. FluxFlixel agrega los FluxHost de Flixel (`fluxscript.FluxHosts`); para que el juego llame a los métodos del script en una clase propia del engine, se agrega su FluxHost con `FluxClass.registerHost('mi.paquete.MiClase', args -> new MiClaseHost(args))` (ver `FluxHosts.hx`).

Ojo con el "sin `import`": una clase que el juego no usa en ninguna parte no queda en el ejecutable, así que tampoco se puede usar desde un script.

## Código

- `src/fluxscript/FluxScript.hx`: el script (cargar, ejecutar, llamar funciones, `on`, `shared`...).
- `src/fluxscript/FluxInterp.hx` y `FluxParser.hx`: el intérprete y el parser de hscript-iris con los agregados.
- `src/fluxscript/FluxFields.hx`: cómo se leen, se cambian y se crean los objetos del juego (para engines con otros nombres).
- `src/fluxscript/FluxSyntax.hx`: los textos con variables.
- `src/fluxscript/FluxAsync.hx`: `task.wait` dentro de las funciones (reescribe lo que sigue a cada espera).
- `src/fluxscript/FluxTasks.hx`: las esperas y las tareas (`FluxTask`).
- `src/fluxscript/FluxLib.hx`: lo de Lua y Luau (`task`, `require`, `print`, `typeof`, `pcall`, `math`, `os`...).
- `src/fluxscript/FluxClasses.hx`: las clases sin `import`.
- `src/fluxscript/FluxClass.hx`: las clases de FluxScript X (`FluxClass`, sus objetos `FluxObject`, `super` y los `FluxHost`).
- `src/fluxscript/FluxHosts.hx`: las clases de Flixel de las que puede heredar una clase de FluxScript X.
- `src/fluxscript/FluxStd.hx`: el `Std` de FluxScript X (`Std.isOfType` con las clases del script).
- `src/fluxscript/FluxFlixel.hx`: lo de Flixel (`FlxColor`, `wait`, `every`, `color`, las esperas con FlxTimer y el preset de los `.hxs`).
- `src/fluxscript/FluxGamepad.hx`: las palancas y los gatillos del control (`getStick`, `getStickStrength`, `getStickAngle` y `getTrigger`).
- `src/fluxscript/psych/FluxPsych.hx`: lo de Psych Engine 1.0 (la API de Lua, el preset de los `.hx` y los archivos en los mods), también en P-Slice Engine.

## Pruebas

```
cd test
haxe test.hxml
```

Prueban lo nuevo de FluxScript sin Flixel (también `task.wait`, `require`, lo de Luau, las clases de FluxScript X, en `TestClases.hx`, la cuenta de las palancas, en `TestGamepad.hx`, y los nombres de otro engine, en `TestFields.hx`) y que los ejemplos se lean bien. `haxe test-cpp.hxml` hace lo mismo en C++.

## Créditos

- FluxScript: joaquinalonso.
- [hscript-iris](https://github.com/crowplexus/hscript-iris) de crowplexus, el HScript de Psych Engine 1.0.
- [Psych Engine](https://github.com/ShadowMario/FNF-PsychEngine) de ShadowMario y su equipo: los nombres y el comportamiento de la API de Lua.
- [P-Slice Engine](https://github.com/Psych-Slice/P-Slice) de mikolka9144: dónde están sus menús, sus diálogos y su shader.
- [Luau](https://luau.org) (Roblox): la idea de `task`, `require`, `typeof` y las ayudas de `math`.
- [RuleScript](https://github.com/Kriptel/RuleScript) de Kriptel y SScript de TahirKarabekiroglu: la idea y la sintaxis de lo de FluxScript X (clases, propiedades, `...resto`, `for (k => v in x)`, `import in`, los tipos revisados).
- [MultiSlice](https://github.com/MultiSliceCrew/MultiSlice) de BrenoCooler98 y StefanDeluxe93 (Apache 2.0): los nombres y los valores de `getStick`, `getStickStrength`, `getStickAngle` y `getTrigger`, y la cuenta de la zona muerta redonda (`FluxGamepad.hx` lo dice en su encabezado, con lo que cambia).
- [HaxeFlixel](https://haxeflixel.com).
