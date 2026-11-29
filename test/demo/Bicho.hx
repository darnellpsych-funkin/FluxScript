package demo;

import fluxscript.FluxClass;

/** Una clase real con FluxHost: el "engine" llama a update y nombre. */
@:keep
class Bicho
{
	public var pasos:Int = 0;
	public var x:Float = 0;

	public function new(x:Float = 0)
		this.x = x;

	public function update(dt:Float):Void
		pasos++;

	public function nombre():String
		return 'bicho';
}

/** El objeto real de una clase del script que hereda de Bicho. */
@:keep
class BichoHost extends Bicho implements FluxHost
{
	public var fluxObject:FluxObject;

	public function new(args:Array<Dynamic>)
		super(args.length > 0 && args[0] != null ? args[0] : 0);

	override public function update(dt:Float):Void
	{
		if (fluxObject != null && fluxObject.overrides('update'))
			fluxObject.callFromEngine('update', [dt]);
		else
			super.update(dt);
	}

	override public function nombre():String
	{
		if (fluxObject != null && fluxObject.overrides('nombre'))
			return fluxObject.callFromEngine('nombre', []);
		return super.nombre();
	}

	public function fluxSuper(name:String, args:Array<Dynamic>):Dynamic
	{
		switch (name)
		{
			case 'update':
				super.update(args[0]);
				return null;
			case 'nombre':
				return super.nombre();
			default:
				return Reflect.callMethod(this, Reflect.field(this, name), args);
		}
	}
}
