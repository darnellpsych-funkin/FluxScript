package fluxscript;

/**
 * `Std` en FluxScript X: el mismo de Haxe, pero `Std.isOfType`, `Std.is` y
 * `Std.downcast` también entienden las clases del script.
 */
@:keep
class FluxStd
{
	public static function isOfType(v:Dynamic, t:Dynamic):Bool
		return FluxClass.isOf(v, t);

	public static function is(v:Dynamic, t:Dynamic):Bool
		return FluxClass.isOf(v, t);

	public static function downcast(value:Dynamic, c:Dynamic):Dynamic
		return FluxClass.isOf(value, c) ? value : null;

	public static function string(s:Dynamic):String
		return Std.string(s);

	public static function int(x:Float):Int
		return Std.int(x);

	public static function parseInt(x:String):Null<Int>
		return Std.parseInt(x);

	public static function parseFloat(x:String):Float
		return Std.parseFloat(x);

	public static function random(x:Int):Int
		return Std.random(x);
}
