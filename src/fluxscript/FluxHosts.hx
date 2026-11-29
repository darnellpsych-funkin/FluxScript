package fluxscript;

import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.group.FlxGroup;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import fluxscript.FluxClass;

/**
 * Las clases de Flixel de las que puede heredar una clase de FluxScript X (`.fluxx`) y
 * que le pasan al script sus métodos (update, draw, destroy, kill, revive y, en los
 * substates, create y close):
 *
 *     class Bola extends FlxSprite {
 *         override function update(elapsed:Float) {
 *             super.update(elapsed);
 *             angle += 180 * elapsed;
 *         }
 *     }
 *
 * FlxBasic, FlxObject, FlxSprite, FlxText, FlxSpriteGroup, FlxGroup y FlxSubState.
 * FluxFlixel las agrega al empezar.
 */
class FluxHosts
{
	static var registered:Bool = false;

	public static function register():Void
	{
		if (registered)
			return;
		registered = true;
		FluxClass.registerHost(Type.getClassName(FlxBasic), args -> new FluxHostBasic());
		FluxClass.registerHost(Type.getClassName(FlxObject), args -> new FluxHostObject(arg(args, 0, 0), arg(args, 1, 0), arg(args, 2, 0), arg(args, 3, 0)));
		FluxClass.registerHost(Type.getClassName(FlxSprite), args -> new FluxHostSprite(arg(args, 0, 0), arg(args, 1, 0), arg(args, 2, null)));
		FluxClass.registerHost(Type.getClassName(FlxText),
			args -> new FluxHostText(arg(args, 0, 0), arg(args, 1, 0), arg(args, 2, 0), arg(args, 3, null), arg(args, 4, 8), arg(args, 5, true)));
		FluxClass.registerHost(Type.getClassName(FlxTypedSpriteGroup), args -> new FluxHostSpriteGroup(arg(args, 0, 0), arg(args, 1, 0), arg(args, 2, 0)));
		FluxClass.registerHost(Type.getClassName(FlxTypedGroup), args -> new FluxHostGroup(arg(args, 0, 0)));
		FluxClass.registerHost(Type.getClassName(FlxSubState), args -> new FluxHostSubState());
	}

	/** El argumento `i` de super(...) (o `def` si no está). */
	public static inline function arg(args:Array<Dynamic>, i:Int, def:Dynamic):Dynamic
		return (args != null && i < args.length && args[i] != null) ? args[i] : def;

	/** Un método de la clase real que el FluxHost no cambia. */
	public static function callReal(host:Dynamic, name:String, args:Array<Dynamic>):Dynamic
	{
		var fn:Dynamic = Reflect.getProperty(host, name);
		if (fn == null || !Reflect.isFunction(fn))
			throw '${Type.getClassName(Type.getClass(host))} no tiene la función "$name"';
		return Reflect.callMethod(host, fn, args != null ? args : []);
	}

	/** Si el script cambia ese método (y entonces el engine llama al del script). */
	public static inline function scripted(object:FluxObject, name:String):Bool
		return object != null && object.overrides(name);
}

@:keep
class FluxHostBasic extends FlxBasic implements FluxHost
{
	public var fluxObject:FluxObject;

	override public function update(elapsed:Float):Void
		if (FluxHosts.scripted(fluxObject, 'update')) fluxObject.callFromEngine('update', [elapsed]); else super.update(elapsed);

	override public function draw():Void
		if (FluxHosts.scripted(fluxObject, 'draw')) fluxObject.callFromEngine('draw', []); else super.draw();

	override public function destroy():Void
		if (FluxHosts.scripted(fluxObject, 'destroy')) fluxObject.callFromEngine('destroy', []); else super.destroy();

	override public function kill():Void
		if (FluxHosts.scripted(fluxObject, 'kill')) fluxObject.callFromEngine('kill', []); else super.kill();

	override public function revive():Void
		if (FluxHosts.scripted(fluxObject, 'revive')) fluxObject.callFromEngine('revive', []); else super.revive();

	public function fluxSuper(name:String, args:Array<Dynamic>):Dynamic
	{
		switch (name)
		{
			case 'update':
				super.update(args[0]);
			case 'draw':
				super.draw();
			case 'destroy':
				super.destroy();
			case 'kill':
				super.kill();
			case 'revive':
				super.revive();
			default:
				return FluxHosts.callReal(this, name, args);
		}
		return null;
	}
}

@:keep
class FluxHostObject extends FlxObject implements FluxHost
{
	public var fluxObject:FluxObject;

	override public function update(elapsed:Float):Void
		if (FluxHosts.scripted(fluxObject, 'update')) fluxObject.callFromEngine('update', [elapsed]); else super.update(elapsed);

	override public function draw():Void
		if (FluxHosts.scripted(fluxObject, 'draw')) fluxObject.callFromEngine('draw', []); else super.draw();

	override public function destroy():Void
		if (FluxHosts.scripted(fluxObject, 'destroy')) fluxObject.callFromEngine('destroy', []); else super.destroy();

	override public function kill():Void
		if (FluxHosts.scripted(fluxObject, 'kill')) fluxObject.callFromEngine('kill', []); else super.kill();

	override public function revive():Void
		if (FluxHosts.scripted(fluxObject, 'revive')) fluxObject.callFromEngine('revive', []); else super.revive();

	public function fluxSuper(name:String, args:Array<Dynamic>):Dynamic
	{
		switch (name)
		{
			case 'update':
				super.update(args[0]);
			case 'draw':
				super.draw();
			case 'destroy':
				super.destroy();
			case 'kill':
				super.kill();
			case 'revive':
				super.revive();
			default:
				return FluxHosts.callReal(this, name, args);
		}
		return null;
	}
}

@:keep
class FluxHostSprite extends FlxSprite implements FluxHost
{
	public var fluxObject:FluxObject;

	override public function update(elapsed:Float):Void
		if (FluxHosts.scripted(fluxObject, 'update')) fluxObject.callFromEngine('update', [elapsed]); else super.update(elapsed);

	override public function draw():Void
		if (FluxHosts.scripted(fluxObject, 'draw')) fluxObject.callFromEngine('draw', []); else super.draw();

	override public function destroy():Void
		if (FluxHosts.scripted(fluxObject, 'destroy')) fluxObject.callFromEngine('destroy', []); else super.destroy();

	override public function kill():Void
		if (FluxHosts.scripted(fluxObject, 'kill')) fluxObject.callFromEngine('kill', []); else super.kill();

	override public function revive():Void
		if (FluxHosts.scripted(fluxObject, 'revive')) fluxObject.callFromEngine('revive', []); else super.revive();

	public function fluxSuper(name:String, args:Array<Dynamic>):Dynamic
	{
		switch (name)
		{
			case 'update':
				super.update(args[0]);
			case 'draw':
				super.draw();
			case 'destroy':
				super.destroy();
			case 'kill':
				super.kill();
			case 'revive':
				super.revive();
			default:
				return FluxHosts.callReal(this, name, args);
		}
		return null;
	}
}

@:keep
class FluxHostText extends FlxText implements FluxHost
{
	public var fluxObject:FluxObject;

	override public function update(elapsed:Float):Void
		if (FluxHosts.scripted(fluxObject, 'update')) fluxObject.callFromEngine('update', [elapsed]); else super.update(elapsed);

	override public function draw():Void
		if (FluxHosts.scripted(fluxObject, 'draw')) fluxObject.callFromEngine('draw', []); else super.draw();

	override public function destroy():Void
		if (FluxHosts.scripted(fluxObject, 'destroy')) fluxObject.callFromEngine('destroy', []); else super.destroy();

	override public function kill():Void
		if (FluxHosts.scripted(fluxObject, 'kill')) fluxObject.callFromEngine('kill', []); else super.kill();

	override public function revive():Void
		if (FluxHosts.scripted(fluxObject, 'revive')) fluxObject.callFromEngine('revive', []); else super.revive();

	public function fluxSuper(name:String, args:Array<Dynamic>):Dynamic
	{
		switch (name)
		{
			case 'update':
				super.update(args[0]);
			case 'draw':
				super.draw();
			case 'destroy':
				super.destroy();
			case 'kill':
				super.kill();
			case 'revive':
				super.revive();
			default:
				return FluxHosts.callReal(this, name, args);
		}
		return null;
	}
}

@:keep
class FluxHostSpriteGroup extends FlxSpriteGroup implements FluxHost
{
	public var fluxObject:FluxObject;

	override public function update(elapsed:Float):Void
		if (FluxHosts.scripted(fluxObject, 'update')) fluxObject.callFromEngine('update', [elapsed]); else super.update(elapsed);

	override public function draw():Void
		if (FluxHosts.scripted(fluxObject, 'draw')) fluxObject.callFromEngine('draw', []); else super.draw();

	override public function destroy():Void
		if (FluxHosts.scripted(fluxObject, 'destroy')) fluxObject.callFromEngine('destroy', []); else super.destroy();

	override public function kill():Void
		if (FluxHosts.scripted(fluxObject, 'kill')) fluxObject.callFromEngine('kill', []); else super.kill();

	override public function revive():Void
		if (FluxHosts.scripted(fluxObject, 'revive')) fluxObject.callFromEngine('revive', []); else super.revive();

	public function fluxSuper(name:String, args:Array<Dynamic>):Dynamic
	{
		switch (name)
		{
			case 'update':
				super.update(args[0]);
			case 'draw':
				super.draw();
			case 'destroy':
				super.destroy();
			case 'kill':
				super.kill();
			case 'revive':
				super.revive();
			default:
				return FluxHosts.callReal(this, name, args);
		}
		return null;
	}
}

@:keep
class FluxHostGroup extends FlxGroup implements FluxHost
{
	public var fluxObject:FluxObject;

	override public function update(elapsed:Float):Void
		if (FluxHosts.scripted(fluxObject, 'update')) fluxObject.callFromEngine('update', [elapsed]); else super.update(elapsed);

	override public function draw():Void
		if (FluxHosts.scripted(fluxObject, 'draw')) fluxObject.callFromEngine('draw', []); else super.draw();

	override public function destroy():Void
		if (FluxHosts.scripted(fluxObject, 'destroy')) fluxObject.callFromEngine('destroy', []); else super.destroy();

	override public function kill():Void
		if (FluxHosts.scripted(fluxObject, 'kill')) fluxObject.callFromEngine('kill', []); else super.kill();

	override public function revive():Void
		if (FluxHosts.scripted(fluxObject, 'revive')) fluxObject.callFromEngine('revive', []); else super.revive();

	public function fluxSuper(name:String, args:Array<Dynamic>):Dynamic
	{
		switch (name)
		{
			case 'update':
				super.update(args[0]);
			case 'draw':
				super.draw();
			case 'destroy':
				super.destroy();
			case 'kill':
				super.kill();
			case 'revive':
				super.revive();
			default:
				return FluxHosts.callReal(this, name, args);
		}
		return null;
	}
}

@:keep
class FluxHostSubState extends FlxSubState implements FluxHost
{
	public var fluxObject:FluxObject;

	override public function create():Void
		if (FluxHosts.scripted(fluxObject, 'create')) fluxObject.callFromEngine('create', []); else super.create();

	override public function update(elapsed:Float):Void
		if (FluxHosts.scripted(fluxObject, 'update')) fluxObject.callFromEngine('update', [elapsed]); else super.update(elapsed);

	override public function draw():Void
		if (FluxHosts.scripted(fluxObject, 'draw')) fluxObject.callFromEngine('draw', []); else super.draw();

	override public function destroy():Void
		if (FluxHosts.scripted(fluxObject, 'destroy')) fluxObject.callFromEngine('destroy', []); else super.destroy();

	override public function close():Void
		if (FluxHosts.scripted(fluxObject, 'close')) fluxObject.callFromEngine('close', []); else super.close();

	public function fluxSuper(name:String, args:Array<Dynamic>):Dynamic
	{
		switch (name)
		{
			case 'create':
				super.create();
			case 'update':
				super.update(args[0]);
			case 'draw':
				super.draw();
			case 'destroy':
				super.destroy();
			case 'close':
				super.close();
			default:
				return FluxHosts.callReal(this, name, args);
		}
		return null;
	}
}
