package fluxscript;

import crowplexus.hscript.Expr;

/**
 * Un objeto real que hace de `super` de una clase del script (FluxScript X) y le pasa
 * sus métodos (update, draw, destroy...) al script, así el engine llama a los del script.
 * FluxFlixel trae los de Flixel (FlxSprite, FlxText, FlxSpriteGroup...); un engine puede
 * agregar los suyos con FluxClass.registerHost.
 */
interface FluxHost
{
	/** El objeto del script (sus variables y su clase). */
	var fluxObject:FluxObject;

	/** Lo que hace `super.metodo(...)` en el script: el método de la clase real. */
	function fluxSuper(name:String, args:Array<Dynamic>):Dynamic;
}

/** `this` mientras corre un método: el objeto (null en los `static`) y la clase que tiene el método. */
class FluxThis
{
	public var object(default, null):FluxObject;
	public var cls(default, null):FluxClass;

	public function new(object:FluxObject, cls:FluxClass)
	{
		this.object = object;
		this.cls = cls;
	}
}

/** `super` dentro de un método: los métodos de la clase padre (o los de la clase real). */
class FluxSuper
{
	public var object(default, null):FluxObject;

	/** La clase del método que usa `super` (super es su padre). */
	public var cls(default, null):FluxClass;

	public function new(object:FluxObject, cls:FluxClass)
	{
		this.object = object;
		this.cls = cls;
	}

	/** `super(...)` en un constructor. */
	public function construct(args:Array<Dynamic>):Void
	{
		if (object == null)
			throw 'super(...) solo va en un constructor';
		var parent:FluxClass = cls.parent;
		if (parent != null)
			FluxClass.construct(object, parent, args);
		else if (cls.realParent != null)
			object.createHost(args);
	}

	/** `super.metodo` (o `super.campo`). */
	public function get(name:String):Dynamic
	{
		if (object == null)
			throw 'super.$name solo va en un método';
		var parent:FluxClass = cls.parent;
		var entry:FluxMethod = parent != null ? parent.findMethod(name) : null;
		var me:FluxObject = object;
		if (entry != null)
			return Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic return entry.call(me, args));
		var host:Dynamic = object.host;
		if (host == null)
			throw 'La clase ${cls.name} no tiene un padre con "$name"';
		if (Std.isOfType(host, FluxHost))
		{
			var real:FluxHost = cast host;
			var field:Dynamic = Reflect.getProperty(host, name);
			if (field != null && !Reflect.isFunction(field))
				return field;
			return Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic return real.fluxSuper(name, args));
		}
		var field:Dynamic = Reflect.getProperty(host, name);
		if (field != null && Reflect.isFunction(field))
			return Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic return Reflect.callMethod(host, field, args));
		return field;
	}
}

/** Un método de una clase del script (y la clase donde está, para su `super`). */
class FluxMethod
{
	public var cls(default, null):FluxClass;
	public var name(default, null):String;
	public var fn(default, null):Dynamic;
	public var isStatic(default, null):Bool;

	public function new(cls:FluxClass, name:String, fn:Dynamic, isStatic:Bool)
	{
		this.cls = cls;
		this.name = name;
		this.fn = fn;
		this.isStatic = isStatic;
	}

	public function call(object:FluxObject, args:Array<Dynamic>):Dynamic
		return cls.interp.callWithThis(isStatic ? null : object, cls, fn, args != null ? args : []);
}

/** Una variable de una clase del script. */
typedef FluxClassVar =
{
	var name:String;
	var expr:Expr;
	var isStatic:Bool;
	@:optional var type:CType;
	@:optional var get:String;
	@:optional var set:String;
}

/**
 * Una clase escrita en un script (FluxScript X, los `.fluxx`), como las de RuleScript y
 * SScript:
 *
 *     class Enemigo extends FlxSprite {
 *         public var vida(default, set):Float = 100;
 *         static var cuantos:Int = 0;
 *         public function new(x:Float, y:Float) {
 *             super(x, y);
 *             makeGraphic(50, 50, FlxColor.RED);
 *             cuantos++;
 *         }
 *         override function update(elapsed:Float) {
 *             super.update(elapsed);
 *             angle += 90 * elapsed;
 *         }
 *         function set_vida(v:Float) {
 *             if (v <= 0) kill();
 *             return vida = v;
 *         }
 *     }
 *
 * Una clase puede heredar de otra del script o de una clase real. Con una clase real,
 * `new` devuelve el objeto real (un FlxSprite que se puede `add`) y, si hay un FluxHost
 * para esa clase, el engine llama a los métodos del script (update, draw, destroy...).
 */
class FluxClass
{
	/** Los objetos reales que hacen de `super` (nombre de la clase real -> cómo crear uno con los argumentos de super(...)). */
	public static var hosts(default, null):Map<String, Array<Dynamic>->FluxHost> = new Map<String, Array<Dynamic>->FluxHost>();

	/** Agrega un FluxHost para una clase real (por su nombre completo, como 'flixel.FlxSprite'). */
	public static function registerHost(className:String, factory:Array<Dynamic>->FluxHost):Void
		hosts.set(className, factory);

	/** Los objetos de clases reales sin FluxHost que son de una clase del script. */
	static var adopted:haxe.ds.ObjectMap<Dynamic, FluxObject> = new haxe.ds.ObjectMap<Dynamic, FluxObject>();

	static var adoptedCount:Int = 0;

	/** El objeto del script de `value` (un objeto de una clase del script o su objeto real), o null. */
	public static function ownerOf(value:Dynamic):FluxObject
	{
		if (value == null)
			return null;
		if (Std.isOfType(value, FluxObject))
			return cast value;
		if (Std.isOfType(value, FluxHost))
			return (cast value : FluxHost).fluxObject;
		if (adoptedCount > 0 && Reflect.isObject(value) && !Std.isOfType(value, String) && adopted.exists(value))
			return adopted.get(value);
		return null;
	}

	/** `cast(valor, Tipo)`: el valor si es de ese tipo (o null), o un error. */
	public static function castTo(value:Dynamic, type:Dynamic):Dynamic
	{
		if (value == null || type == null || isOf(value, type))
			return value;
		throw 'cast: ${typeLabel(value)} no es ${typeLabel(type, true)}';
	}

	/** El nombre del tipo de un valor (o de un tipo, con `isType`) para los errores. */
	public static function typeLabel(value:Dynamic, ?isType:Bool = false):String
	{
		if (value == null)
			return 'null';
		if (Std.isOfType(value, FluxClass))
			return (cast value : FluxClass).name;
		if (isType && Std.isOfType(value, Class))
			return Type.getClassName(cast value);
		var owner:FluxObject = ownerOf(value);
		if (owner != null)
			return owner.cls.name;
		return switch (Type.typeof(value))
		{
			case TInt: 'Int ($value)';
			case TFloat: 'Float ($value)';
			case TBool: 'Bool ($value)';
			case TFunction: 'Function';
			case TClass(c) if (c == String): 'String';
			case TClass(c): Type.getClassName(c);
			case TEnum(en): Type.getEnumName(en);
			case TObject: 'Object';
			default: Std.string(Type.typeof(value));
		}
	}

	/** `valor is Tipo` con las clases del script (y las reales). */
	public static function isOf(value:Dynamic, type:Dynamic):Bool
	{
		if (value == null || type == null)
			return false;
		if (Std.isOfType(type, FluxClass))
		{
			var owner:FluxObject = ownerOf(value);
			return owner != null && owner.cls.inherits(cast type);
		}
		var owner:FluxObject = ownerOf(value);
		if (owner != null && Std.isOfType(value, FluxObject))
			return owner.host != null && Std.isOfType(owner.host, type);
		return Std.isOfType(value, type);
	}

	static function adopt(real:Dynamic, object:FluxObject):Void
	{
		if (!adopted.exists(real))
			adoptedCount++;
		adopted.set(real, object);
	}

	/** Se olvidan los objetos de las clases de un intérprete (al cerrar su script). */
	public static function forget(interp:FluxInterp):Void
	{
		if (adoptedCount == 0)
			return;
		for (real in [for (k in adopted.keys()) k])
			if (adopted.get(real).cls.interp == interp)
			{
				adopted.remove(real);
				adoptedCount--;
			}
	}

	public var name(default, null):String;

	/** El nombre de lo que va después de `extends` (o null). */
	public var superName(default, null):String;

	public var interp(default, null):FluxInterp;

	/** La clase padre del script (null si no tiene o si es una clase real). */
	public var parent(get, never):FluxClass;

	/** La clase real de la que hereda (la de su padre si el padre es del script), o null. */
	public var realParent(get, never):Class<Dynamic>;

	var decl:ClassDecl;
	var resolved:Bool = false;
	var parentClass:FluxClass = null;
	var realClass:Class<Dynamic> = null;
	var finalized:Bool = false;
	var staticsReady:Bool = false;

	var vars:Array<FluxClassVar> = [];
	var props:Map<String, FluxClassVar> = new Map<String, FluxClassVar>();
	var declared:Map<String, Bool> = new Map<String, Bool>();
	var methods:Map<String, FluxMethod> = new Map<String, FluxMethod>();
	var staticMethods:Map<String, FluxMethod> = new Map<String, FluxMethod>();
	var statics:Map<String, Dynamic> = new Map<String, Dynamic>();
	var staticNames:Map<String, Bool> = new Map<String, Bool>();
	var methodCache:Map<String, FluxMethod> = new Map<String, FluxMethod>();
	var realFields:Map<String, Bool> = null;

	/** Los valores iniciales de las variables (funciones, para que vean lo de afuera de la clase). */
	var initializers:Map<String, Dynamic> = new Map<String, Dynamic>();

	public function new(decl:ClassDecl, interp:FluxInterp)
	{
		this.decl = decl;
		this.interp = interp;
		name = decl.name;
		superName = decl.extend != null ? typeName(decl.extend) : null;
		for (field in decl.fields)
		{
			var isStatic:Bool = field.access != null && field.access.indexOf(AStatic) >= 0;
			switch (field.kind)
			{
				case KVar(v):
					var entry:FluxClassVar = {
						name: field.name,
						expr: v.expr,
						isStatic: isStatic,
						type: v.type,
						get: v.get,
						set: v.set
					};
					if (isStatic)
						staticNames.set(field.name, true);
					else
					{
						vars.push(entry);
						declared.set(field.name, true);
					}
					if (v.get == 'get' || v.set == 'set')
						props.set(field.name, entry);
					if (isStatic)
						vars.push(entry);
				case KFunction(_):
					if (isStatic)
						staticNames.set(field.name, true);
			}
		}
	}

	/** El nombre de un tipo (`flixel.FlxSprite`, `Enemigo`...). */
	public static function typeName(t:CType):String
	{
		return switch (t)
		{
			case CTPath(path): path.pack.concat([path.name]).join('.');
			case CTParent(inner): typeName(inner);
			default: null;
		}
	}

	function get_parent():FluxClass
	{
		resolve();
		return parentClass;
	}

	function get_realParent():Class<Dynamic>
	{
		resolve();
		return parentClass != null ? parentClass.realParent : realClass;
	}

	/** Busca la clase de `extends` (la primera vez que se usa la clase). */
	function resolve():Void
	{
		if (resolved)
			return;
		resolved = true;
		if (superName == null)
			return;
		var found:Dynamic = interp.findType(superName);
		if (Std.isOfType(found, FluxClass))
		{
			parentClass = cast found;
			if (parentClass == this || parentClass.inherits(this))
			{
				parentClass = null;
				throw 'La clase $name no puede heredar de sí misma';
			}
		}
		else if (found != null && Std.isOfType(found, Class))
			realClass = cast found;
		else
			throw 'La clase $name hereda de "$superName", que no existe';
	}

	/** Si esta clase es `other` o hereda de ella. */
	public function inherits(other:FluxClass):Bool
	{
		var c:FluxClass = this;
		var steps:Int = 0;
		while (c != null && steps++ < 256)
		{
			if (c == other)
				return true;
			c = c.parent;
		}
		return false;
	}

	/** Si la clase es la de esa declaración. */
	public inline function isFrom(other:ClassDecl):Bool
		return decl == other;

	/**
	 * Crea las funciones de los métodos (con las variables de afuera que haya en ese
	 * momento, como las funciones del script). Pasa cuando el script llega a la clase, o
	 * antes si se usa antes.
	 */
	public function finalize():Void
	{
		if (finalized)
			return;
		finalized = true;
		for (field in decl.fields)
			switch (field.kind)
			{
				case KFunction(f):
					var isStatic:Bool = field.access != null && field.access.indexOf(AStatic) >= 0;
					var method:FluxMethod = new FluxMethod(this, field.name, interp.makeMethod(f, field.name), isStatic);
					if (isStatic)
						staticMethods.set(field.name, method);
					else
						methods.set(field.name, method);
				default:
			}
		for (v in vars)
			if (v.expr != null)
				initializers.set((v.isStatic ? 'static ' : '') + v.name, interp.makeInitializer(v.expr));
		methodCache = new Map<String, FluxMethod>();
	}

	function initialValue(object:FluxObject, v:FluxClassVar):Dynamic
	{
		var fn:Dynamic = initializers.get((v.isStatic ? 'static ' : '') + v.name);
		if (fn == null)
			return null;
		var value:Dynamic = interp.callWithThis(object, this, fn, []);
		if (v.type != null && value != null)
			interp.checkType(value, v.type, 'La variable "$name.${v.name}"');
		return value;
	}

	/** Todo listo para usar la clase: el padre, los métodos y las variables `static`. */
	public function prepare():Void
	{
		resolve();
		if (parentClass != null)
			parentClass.prepare();
		finalize();
		if (staticsReady)
			return;
		staticsReady = true;
		for (v in vars)
			if (v.isStatic)
				statics.set(v.name, initialValue(null, v));
		if (realParent != null && !hosts.exists(Type.getClassName(realParent)))
		{
			var realNames:Array<String> = Type.getInstanceFields(realParent);
			var overridden:Array<String> = [for (m in methods.keys()) if (m != 'new' && realNames.indexOf(m) >= 0) m];
			if (overridden.length > 0 && interp.warningHandler != null)
				interp.warningHandler('$name hereda de ${Type.getClassName(realParent)}: el juego no llama a ${overridden.join(', ')} de la clase del script (usa una clase con FluxHost, como FlxSprite)');
		}
	}

	// ----- Métodos -----

	/** El método `name` de esta clase o de sus padres del script (null si no hay). */
	public function findMethod(name:String):FluxMethod
	{
		if (!finalized)
			prepare();
		if (methodCache.exists(name))
			return methodCache.get(name);
		var found:FluxMethod = methods.get(name);
		if (found == null && parent != null)
			found = parent.findMethod(name);
		methodCache.set(name, found);
		return found;
	}

	/** Si la clase (o un padre del script) tiene ese método. */
	public inline function hasMethod(name:String):Bool
		return findMethod(name) != null;

	// ----- Variables -----

	/** La propiedad `name` (con get_/set_) de esta clase o de sus padres. */
	public function findProp(name:String):FluxClassVar
	{
		var c:FluxClass = this;
		while (c != null)
		{
			var prop:FluxClassVar = c.props.get(name);
			if (prop != null && !prop.isStatic)
				return prop;
			c = c.parent;
		}
		return null;
	}

	/** Si la clase (o un padre del script) declara la variable `name` (no static). */
	public function declares(name:String):Bool
	{
		var c:FluxClass = this;
		while (c != null)
		{
			if (c.declared.exists(name))
				return true;
			c = c.parent;
		}
		return false;
	}

	/** Los valores iniciales de las variables, de la clase de más arriba a esta. */
	function initVars(object:FluxObject):Void
	{
		if (parent != null)
			parent.initVars(object);
		for (v in vars)
			if (!v.isStatic)
				object.fields.set(v.name, initialValue(object, v));
	}

	/** Los campos de la clase real (para usarlos sin `this.` en los métodos). */
	public function realHasField(name:String):Bool
	{
		var real:Class<Dynamic> = realParent;
		if (real == null)
			return false;
		var root:FluxClass = this;
		while (root.parent != null)
			root = root.parent;
		if (root.realFields == null)
		{
			root.realFields = new Map<String, Bool>();
			for (field in Type.getInstanceFields(real))
				root.realFields.set(field, true);
		}
		// las propiedades sin variable (como `cameras` de Flixel) solo aparecen por su get_/set_
		return root.realFields.exists(name) || root.realFields.exists('get_' + name) || root.realFields.exists('set_' + name);
	}

	// ----- static -----

	/** La clase (esta o un padre) que tiene el static `name`, o null. */
	public function staticOwner(name:String):FluxClass
	{
		var c:FluxClass = this;
		while (c != null)
		{
			if (c.staticNames.exists(name))
				return c;
			c = c.parent;
		}
		return null;
	}

	public function getStatic(name:String):Dynamic
	{
		prepare();
		var owner:FluxClass = staticOwner(name);
		if (owner != null)
		{
			owner.prepare();
			var method:FluxMethod = owner.staticMethods.get(name);
			if (method != null)
				return Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic return method.call(null, args));
			return owner.statics.get(name);
		}
		var real:Class<Dynamic> = realParent;
		if (real != null)
			return Reflect.getProperty(real, name);
		throw 'La clase $name no tiene "$name"';
	}

	public function setStatic(name:String, value:Dynamic):Dynamic
	{
		prepare();
		var owner:FluxClass = staticOwner(name);
		if (owner != null)
		{
			owner.prepare();
			if (owner.staticMethods.exists(name))
				throw 'No se puede cambiar la función static "$name"';
			owner.statics.set(name, value);
			return value;
		}
		var real:Class<Dynamic> = realParent;
		if (real != null)
		{
			Reflect.setProperty(real, name, value);
			return value;
		}
		throw 'La clase ${this.name} no tiene el static "$name"';
	}

	// ----- Crear objetos -----

	/** `new Clase(...)`: el objeto real si hereda de una clase real, o un FluxObject. */
	public function instantiate(args:Array<Dynamic>):Dynamic
	{
		prepare();
		var object:FluxObject = new FluxObject(this);
		initVars(object);
		construct(object, this, args != null ? args : []);
		if (realParent != null && object.host == null)
			object.createHost([]);
		return object.self;
	}

	/** El constructor de `cls` (o el de un padre si no tiene) para `object`. */
	public static function construct(object:FluxObject, cls:FluxClass, args:Array<Dynamic>):Void
	{
		var c:FluxClass = cls;
		while (c != null)
		{
			c.prepare();
			var ctor:FluxMethod = c.methods.get('new');
			if (ctor != null)
			{
				ctor.call(object, args);
				return;
			}
			if (c.parent == null)
				break;
			c = c.parent;
		}
		// ningún constructor del script: los argumentos van a la clase real
		if (cls.realParent != null && object.host == null)
			object.createHost(args);
	}

	/** El objeto real de una clase real (con su FluxHost si hay uno). */
	@:allow(fluxscript.FluxObject)
	function makeHost(object:FluxObject, args:Array<Dynamic>):Dynamic
	{
		var real:Class<Dynamic> = realParent;
		var factory:Array<Dynamic>->FluxHost = hosts.get(Type.getClassName(real));
		if (factory != null)
		{
			var host:FluxHost = factory(args);
			host.fluxObject = object;
			return host;
		}
		var instance:Dynamic = Type.createInstance(real, args);
		adopt(instance, object);
		return instance;
	}

	/** Un error de un método que llamó el engine (update, draw...): se avisa en el script y sigue. */
	public function report(message:String):Void
	{
		if (interp.script != null)
			interp.script.error(message);
		else
			trace('[FluxScript] $name: $message');
	}

	public function toString():String
		return 'Class<$name>';
}

/** Un objeto de una clase del script. */
class FluxObject
{
	public var cls(default, null):FluxClass;

	/** Las variables del objeto. */
	public var fields(default, null):Map<String, Dynamic> = new Map<String, Dynamic>();

	/** El objeto real si la clase hereda de una clase real (lo crea super(...)). */
	public var host(default, null):Dynamic = null;

	/** Lo que es `this`: el objeto real si hay uno, o este. */
	public var self(get, never):Dynamic;

	var accessing:Map<String, Bool> = new Map<String, Bool>();
	var bound:Map<String, Dynamic> = new Map<String, Dynamic>();

	public function new(cls:FluxClass)
		this.cls = cls;

	inline function get_self():Dynamic
		return host != null ? host : this;

	/** Crea el objeto real (super(...) de una clase real). */
	public function createHost(args:Array<Dynamic>):Void
	{
		if (host != null)
			throw 'super(...) se llamó dos veces en ${cls.name}';
		host = cls.makeHost(this, args);
	}

	/** Si el objeto tiene `name` (variable, propiedad, método o campo de su clase real). */
	public function has(name:String):Bool
	{
		if (fields.exists(name) || cls.declares(name) || cls.hasMethod(name))
			return true;
		return host != null && cls.realHasField(name);
	}

	/** Si la clase del script tiene su propio `name` (para que el engine llame a ese). */
	public inline function overrides(name:String):Bool
		return cls.hasMethod(name);

	public function get(name:String):Dynamic
	{
		var prop:FluxClassVar = cls.findProp(name);
		if (prop != null && prop.get == 'get' && !accessing.exists(name))
			return accessor('get_' + name, name, []);
		if (fields.exists(name))
			return fields.get(name);
		if (cls.hasMethod(name))
			return method(name);
		if (host != null)
			return Reflect.getProperty(host, name);
		if (prop != null || cls.declares(name))
			return null;
		throw '${cls.name} no tiene "$name"';
	}

	public function set(name:String, value:Dynamic):Dynamic
	{
		var prop:FluxClassVar = cls.findProp(name);
		if (prop != null && prop.set == 'set' && !accessing.exists(name))
		{
			accessor('set_' + name, name, [value]);
			return value;
		}
		if (fields.exists(name) || cls.declares(name))
		{
			fields.set(name, value);
			return value;
		}
		if (host != null && cls.realHasField(name))
		{
			Reflect.setProperty(host, name, value);
			return value;
		}
		fields.set(name, value);
		return value;
	}

	/** Llama a un método del objeto. */
	public function call(name:String, ?args:Array<Dynamic>):Dynamic
	{
		var entry:FluxMethod = cls.findMethod(name);
		if (entry != null)
			return entry.call(this, args);
		if (host != null)
		{
			var fn:Dynamic = Reflect.getProperty(host, name);
			if (fn != null && Reflect.isFunction(fn))
				return Reflect.callMethod(host, fn, args != null ? args : []);
		}
		throw '${cls.name} no tiene la función "$name"';
	}

	/**
	 * Lo que usa un FluxHost: llama al método del script y, si falla, avisa en el script
	 * (el juego sigue).
	 */
	public function callFromEngine(name:String, args:Array<Dynamic>):Dynamic
	{
		try
		{
			return call(name, args);
		}
		catch (e:Dynamic)
		{
			cls.report('Error en ${cls.name}.$name: ' + FluxScript.errorText(e));
		}
		return null;
	}

	function method(name:String):Dynamic
	{
		var fn:Dynamic = bound.get(name);
		if (fn == null)
		{
			var me:FluxObject = this;
			fn = Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic return me.call(name, args));
			bound.set(name, fn);
		}
		return fn;
	}

	/** get_x / set_x: adentro, `x` es la variable misma. */
	function accessor(fn:String, field:String, args:Array<Dynamic>):Dynamic
	{
		accessing.set(field, true);
		try
		{
			var result:Dynamic = call(fn, args);
			accessing.remove(field);
			return result;
		}
		catch (e:Dynamic)
		{
			accessing.remove(field);
			throw e;
		}
	}

	public function toString():String
	{
		if (cls.hasMethod('toString'))
			return Std.string(call('toString'));
		return cls.name;
	}
}
