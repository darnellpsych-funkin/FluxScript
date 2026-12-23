package fluxscript;

/**
 * Cómo lee, cambia y crea FluxScript los objetos del juego.
 *
 * En Psych Engine y sus forks no hay que tocar nada: es lo mismo que Reflect. Un engine
 * cuyos objetos tienen otros nombres que en Psych (el juego base de FNF, por ejemplo) pone
 * acá su traducción, y así los scripts de siempre (`boyfriend.curCharacter`, `health = 2`,
 * `new Character(0, 0, 'pico')`) siguen andando:
 *
 *   FluxFields.getter = function(obj:Dynamic, name:String):Dynamic {
 *       if (obj is BaseCharacter && name == 'curCharacter')
 *           return (obj : BaseCharacter).characterId;
 *       return FluxFields.UNHANDLED; // no es mío: se lee el campo de verdad
 *   };
 */
class FluxFields
{
	/** Lo que devuelve `getter` cuando el campo no es suyo. */
	public static var UNHANDLED:Dynamic = new FluxUnhandled();

	/** Lee `obj.name`, o devuelve UNHANDLED para que se lea el campo de verdad. */
	public static var getter:(obj:Dynamic, name:String) -> Dynamic = null;

	/** Cambia `obj.name`. Devuelve false para que se cambie el campo de verdad. */
	public static var setter:(obj:Dynamic, name:String, value:Dynamic) -> Bool = null;

	/** Los campos del padre (el estado del juego) que los scripts usan directo, o null para los de su clase. */
	public static var parentFields:(parent:Dynamic) -> Array<String> = null;

	/** Crea un objeto (`new Clase(...)`), o devuelve null para crearlo como siempre. */
	public static var creator:(cls:Dynamic, args:Array<Dynamic>) -> Dynamic = null;

	public static function get(obj:Dynamic, name:String):Dynamic
	{
		if (getter != null)
		{
			var value:Dynamic = getter(obj, name);
			if (value != UNHANDLED)
				return value;
		}
		return Reflect.getProperty(obj, name);
	}

	public static function set(obj:Dynamic, name:String, value:Dynamic):Void
	{
		if (setter == null || !setter(obj, name, value))
			Reflect.setProperty(obj, name, value);
	}

	public static function fieldsOf(parent:Dynamic):Array<String>
	{
		if (parent == null)
			return [];
		if (parentFields != null)
		{
			var names:Array<String> = parentFields(parent);
			if (names != null)
				return names;
		}
		var cls:Class<Dynamic> = Type.getClass(parent);
		return cls != null ? Type.getInstanceFields(cls) : [];
	}

	public static function create(cls:Dynamic, args:Array<Dynamic>):Dynamic
	{
		if (creator != null)
		{
			var made:Dynamic = creator(cls, args);
			if (made != null)
				return made;
		}
		return Type.createInstance(cls, args);
	}
}

/** El tipo de FluxFields.UNHANDLED. */
private class FluxUnhandled
{
	public function new() {}

	public function toString():String
		return 'UNHANDLED';
}
