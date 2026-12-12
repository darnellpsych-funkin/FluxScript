package fluxscript;

#if (flixel && FLX_GAMEPAD)
import flixel.FlxG;
import flixel.input.gamepad.FlxGamepad as Gamepad;
import flixel.input.gamepad.FlxGamepadAnalogStick;
#end

/**
 * Las palancas y los gatillos del control para los scripts: `getStick`, `getStickStrength`,
 * `getStickAngle` y `getTrigger` (FluxFlixel las pone si el engine no puso las suyas), con los
 * mismos nombres y valores que en MultiSlice y en Flux Engine:
 *
 *     var palanca = getStick();          // {x, y}, de -1 a 1 (abajo y derecha positivos)
 *     var otra = getStick('right');      // la palanca derecha (también getStick(false))
 *     var fuerza = getStickStrength();   // de 0 a 1
 *     var angulo = getStickAngle();      // en grados: 0 es la derecha y 90 arriba; -1 en el centro
 *     var gatillo = getTrigger('right'); // de 0 a 1
 *
 * El último parámetro (opcional) es el número del control; sin él, el último que se usó.
 *
 * La palanca se lee con una zona muerta redonda: dentro de `deadZone` (25%) da 0, y desde ahí
 * crece hasta 1 en `outerZone` (95%), así el borde de la zona muerta no da un salto. Un engine que
 * ya lee las palancas a su manera (como Flux Engine, con su opción de zona muerta) pone `reader`, y
 * los scripts usan lo del engine.
 *
 * La cuenta de la zona muerta y los nombres de las funciones vienen de MultiSlice
 * (https://github.com/MultiSliceCrew/MultiSlice: AnalogStick.hx y GamepadAnalog.hx, commits db50b9a y
 * fa558f7, y sus funciones de Lua, commit 49329f5), de BrenoCooler98 y StefanDeluxe93, licencia
 * Apache 2.0. Cambia: getStick devuelve {x, y} en vez de una lista, y el engine puede poner su lectura.
 */
class FluxGamepad
{
	/** La zona muerta (de 0 a 1), si el engine no puso `reader`. */
	public static var deadZone:Float = 0.25;

	/** Desde qué distancia (de 0 a 1) la palanca cuenta como empujada del todo. */
	public static var outerZone:Float = 0.95;

	/**
	 * Para el engine: lee la palanca izquierda (`left`) o la derecha de un control (`gamepadID`, o el
	 * último que se usó si es null), de -1 a 1 y ya sin la zona muerta.
	 */
	public static var reader:Null<(left:Bool, gamepadID:Null<Int>) -> {x:Float, y:Float}> = null;

	/** Una posición de la palanca (de -1 a 1, abajo y derecha positivos) sin la zona muerta. */
	public static function scaled(x:Float, y:Float):{x:Float, y:Float}
	{
		x = clamp(x);
		y = clamp(y);
		final length:Float = Math.sqrt(x * x + y * y);
		if (length <= 0 || length <= deadZone)
			return {x: 0, y: 0};
		final amount:Float = Math.min(1, (length - deadZone) / Math.max(0.0001, outerZone - deadZone));
		return {x: x / length * amount, y: y / length * amount};
	}

	/** Qué tan empujada está una posición que ya no tiene la zona muerta, de 0 a 1. */
	public static function strengthOf(value:{x:Float, y:Float}):Float
		return Math.min(1, Math.sqrt(value.x * value.x + value.y * value.y));

	/** El ángulo de una posición en grados (0 es la derecha y 90 arriba), o NaN en el centro. */
	public static function angleOf(value:{x:Float, y:Float}):Float
	{
		if (value.x == 0 && value.y == 0)
			return Math.NaN;
		var degrees:Float = Math.atan2(-value.y, value.x) * 180 / Math.PI;
		if (degrees < 0)
			degrees += 360;
		return degrees;
	}

	/**
	 * El lado que pide un script: el izquierdo, salvo con `false` o `'right'`. (Sin `side != false`:
	 * en C++ un texto comparado con false no da lo mismo que en los otros targets.)
	 */
	public static function isLeft(side:Dynamic):Bool
	{
		if (Std.isOfType(side, Bool))
			return (side : Bool);
		if (Std.isOfType(side, String))
			return Std.string(side).toLowerCase() != 'right';
		return true;
	}

	/** El número de control que pide un script, o null (el último que se usó). */
	public static function idOf(value:Dynamic):Null<Int>
	{
		if (value == null)
			return null;
		final number:Float = Std.parseFloat(Std.string(value));
		return Math.isNaN(number) ? null : Std.int(number);
	}

	static inline function clamp(value:Float):Float
		return Math.isNaN(value) ? 0 : Math.max(-1, Math.min(1, value));

	#if (flixel && FLX_GAMEPAD)
	/** `getStick`: la palanca, de -1 a 1 en cada eje y sin la zona muerta. */
	public static function stick(left:Bool = true, ?gamepadID:Int):{x:Float, y:Float}
	{
		if (reader != null)
		{
			final value = reader(left, gamepadID);
			return value != null ? value : {x: 0, y: 0};
		}
		final pad:Null<Gamepad> = gamepad(gamepadID);
		if (pad == null || pad.mapping == null)
			return {x: 0, y: 0};
		final mapped:Null<FlxGamepadAnalogStick> = left ? pad.mapping.leftStick : pad.mapping.rightStick;
		if (mapped == null)
			return {x: 0, y: 0};
		// los ejes sin la zona muerta de Flixel, que es cuadrada salvo que el engine la cambie
		final x:Float = @:privateAccess pad.getAxisValue(mapped.x);
		final y:Float = @:privateAccess pad.getAxisValue(mapped.y);
		return scaled(x, y);
	}

	/** `getStickStrength`: qué tan empujada está la palanca, de 0 a 1. */
	public static function strength(left:Bool = true, ?gamepadID:Int):Float
		return strengthOf(stick(left, gamepadID));

	/** `getStickAngle`: el ángulo de la palanca en grados, o NaN en el centro (en los scripts, -1). */
	public static function angle(left:Bool = true, ?gamepadID:Int):Float
		return angleOf(stick(left, gamepadID));

	/** `getTrigger`: qué tan apretado está un gatillo, de 0 a 1. */
	public static function trigger(left:Bool = true, ?gamepadID:Int):Float
	{
		final pad:Null<Gamepad> = gamepad(gamepadID);
		if (pad == null)
			return 0;
		final value:Float = pad.getAxis(left ? LEFT_TRIGGER : RIGHT_TRIGGER);
		return Math.isNaN(value) ? 0 : Math.max(0, Math.min(1, value));
	}

	/** Un control por su número, o el último que se usó. */
	public static function gamepad(?id:Int):Null<Gamepad>
	{
		if (FlxG.gamepads == null)
			return null;
		if (id != null)
			return FlxG.gamepads.getByID(id);
		return FlxG.gamepads.lastActive != null ? FlxG.gamepads.lastActive : FlxG.gamepads.getFirstActiveGamepad();
	}
	#end
}
