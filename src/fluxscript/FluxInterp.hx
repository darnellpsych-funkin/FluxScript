package fluxscript;

import crowplexus.hscript.Expr;
import crowplexus.hscript.Interp;
import crowplexus.hscript.Tools;
import fluxscript.FluxClass;

/**
 * El intérprete de FluxScript: el de HScript (hscript-iris) con estos agregados:
 *
 *  - Los campos del "padre" (el estado del juego: PlayState, un menú...) se usan
 *    directo, para leer y para cambiar: `health = 2`, `songScore += 100`,
 *    `boyfriend.visible = false`.
 *  - Sin `import`: un nombre con mayúscula que no existe se busca como clase
 *    (FluxClasses). Un `import` de algo que no existe avisa (warningHandler) y no
 *    corta el script. `import paquete.*;` no hace falta y no avisa.
 *  - `for (x in null)` no hace nada en vez de cortar el script.
 *  - executeNested: importCode/loadstring desde una función no le borran sus variables.
 *  - callProtected: un error atrapado desde Haxe (pcall) no rompe las variables locales.
 *  - `i++` / `i--` sobre variables locales (hscript-iris 1.1 no las cambiaba).
 *  - Los campos de los objetos pasan por FluxFields: un engine puede traducir los nombres
 *    de Psych a los suyos.
 *  - Si el juego llama solo a una función del script (el onComplete de un FlxTween, una
 *    señal...) y falla, el error se avisa y el juego sigue.
 *
 * En FluxScript X (`expanded`, los `.fluxx`) además: las clases del script (FluxClass),
 * con `this`, `super`, propiedades y `static`; `valor is Tipo`, `cast`, valores por
 * defecto, `...resto` y `f(...lista)`; `for (k => v in x)`; propiedades del script;
 * `import Clase.campoStatic`, `import` de clases de otros `.fluxx`; y, como SScript, los
 * tipos de las variables se revisan (`var n:Int = 1.5` es un error).
 */
class FluxInterp extends Interp
{
	/** El objeto cuyos campos el script usa directo (o null). */
	public var parent(default, set):Dynamic = null;

	/** Avisos que no cortan el script (un `import` de algo que no existe). */
	public var warningHandler:String->Void = null;

	/** FluxScript X: clases, `this`, `super`, `is` y `...resto`. */
	public var expanded:Bool = false;

	/** El script de este intérprete (para los errores de los métodos que llama el engine). */
	public var script:FluxScript = null;

	/** `this` de los métodos que se están ejecutando (el último es el de ahora). */
	var thisStack:Array<FluxThis> = [];

	/** Las propiedades del script (`var x(get, set)` fuera de una clase): nombre -> [get, set]. */
	var scriptProps:Map<String, Array<String>> = new Map<String, Array<String>>();

	/** Las propiedades cuyo get_/set_ se está ejecutando (adentro, `x` es la variable misma). */
	var propAccessing:Map<String, Bool> = new Map<String, Bool>();

	var parentFields:Map<String, Bool> = new Map<String, Bool>();

	/** Cuántas llamadas del engine al script están en curso (con 0, a la función la llamó Haxe solo). */
	var running:Int = 0;

	public function new()
	{
		super();
		showPosOnLog = false;
		depth = 0; // hscript lo pone recién en execute (y executeNested lo guarda antes)
		inTry = false;
	}

	function set_parent(value:Dynamic):Dynamic
	{
		parent = value;
		parentFields = new Map<String, Bool>();
		for (field in FluxFields.fieldsOf(value))
			parentFields.set(field, true);
		return value;
	}

	/** Si `id` es un campo del padre que el script no tapó con una variable propia. */
	public inline function isParentField(id:String):Bool
		return parent != null && parentFields.exists(id) && !locals.exists(id) && !variables.exists(id);

	override function resolve(id:String):Dynamic
	{
		var local = locals.get(id);
		if (local != null)
			return local.r;
		if (expanded && thisStack.length > 0)
		{
			var found:Dynamic = resolveThis(id);
			if (found != NOT_FOUND)
				return found;
		}
		if (expanded && scriptProps.exists(id))
			return getProperty(id);
		if (variables.exists(id))
			return variables.get(id);
		if (imports.exists(id))
			return imports.get(id);
		if (parent != null && parentFields.exists(id))
			return FluxFields.get(parent, id);

		// sin import: FlxBackdrop, BitmapData, HealthIcon...
		var first:Int = StringTools.fastCodeAt(id, 0);
		if (first >= 'A'.code && first <= 'Z'.code)
		{
			var found:Dynamic = FluxClasses.find(id);
			if (found != null)
			{
				imports.set(id, found);
				return found;
			}
		}
		error(EUnknownVariable(id));
		return null;
	}

	override public function getOrImportClass(name:String):Dynamic
	{
		var found:Dynamic = FluxClasses.resolvePath(name);
		if (found != null)
			return found;
		found = super.getOrImportClass(name);
		if (found == null && FluxClasses.resolver != null)
			found = FluxClasses.resolver(name); // nombres de otros engines (los pone el engine)
		return found;
	}

	/**
	 * `import` de algo que no existe: avisa (con el aviso del script) y sigue. En FluxScript X
	 * además las clases, las propiedades, `...lista`, los valores por defecto y los tipos.
	 */
	override public function expr(e:Expr):Dynamic
	{
		#if hscriptPos
		curExpr = e;
		#end
		switch (Tools.expr(e))
		{
			case EImport(path, alias):
				if (crowplexus.iris.Iris.blocklistImports.contains(path))
					error(ECustom('No se puede importar "$path"'));
				var found:Dynamic = getOrImportClass(path);
				if (found == null && expanded && importExtra(path, alias))
					return null;
				if (found == null)
				{
					// `import flixel.*;` llega como "flixel": no hace falta (las clases se usan sin import)
					var last:String = path.substr(path.lastIndexOf('.') + 1);
					var isPackage:Bool = last.length > 0 && last.charAt(0) == last.charAt(0).toLowerCase();
					if (!isPackage && warningHandler != null)
						warningHandler('import: no existe "$path"');
					return null;
				}
				imports.set(path.substr(path.lastIndexOf('.') + 1), found);
				if (alias != null)
					imports.set(alias, found);
				return null;
			case EMeta(name, _, _) if (expanded && name == FluxParser.CLASS_META):
				var decl:ClassDecl = FluxParser.classOf(e);
				if (decl != null)
					declareClass(decl).finalize();
				return null;
			case EMeta(name, args, inner) if (expanded && name == FluxParser.PROP_META):
				declareProperty(args, inner);
				return null;
			case EMeta(name, _, inner) if (expanded && name == FluxParser.SPREAD_META):
				return expr(inner);
			case ECall(fn, params) if (expanded && hasSpread(params)):
				var args:Array<Dynamic> = spreadArgs(params);
				switch (Tools.expr(fn))
				{
					case EField(target, f, safe):
						var obj:Dynamic = expr(target);
						if (obj == null)
						{
							if (safe)
								return null;
							error(EInvalidAccess(f));
						}
						return fcall(obj, f, args);
					default:
						return call(null, expr(fn), args);
				}
			case ENew(cl, params) if (expanded && hasSpread(params)):
				return cnew(cl, spreadArgs(params));
			case EArrayDecl(items) if (expanded && hasSpread(items)):
				return spreadArgs(items);
			case EVar(n, t, v, isConst) if (expanded && t != null && v != null):
				// como SScript: `var n:Int = 1.5` es un error
				var value:Dynamic = expr(v);
				checkType(value, t, 'La variable "$n"');
				declared.push({n: n, old: locals.get(n)});
				locals.set(n, {r: value, const: isConst});
				return null;
			case EFunction(params, body, name, ret) if (expanded && (thisStack.length > 0 || hasRest(params) || hasDefaults(params))):
				return makeFunction(e, params, body, name, ret);
			case EField(_, _, _) if (expanded):
				// `flixel.util.FlxColor.RED`, `demo.MiClase`: una clase con su paquete, sin import
				var path:String = packagePath(e);
				if (path != null)
				{
					var found:Dynamic = resolvePackagePath(path);
					if (found != NOT_FOUND)
						return found;
				}
				return super.expr(e);
			default:
				return super.expr(e);
		}
	}

	/** `a.b.C` si `e` es una cadena de nombres que empieza con uno que no existe en minúscula (un paquete), o null. */
	function packagePath(e:Expr):String
	{
		var parts:Array<String> = [];
		var current:Expr = e;
		while (true)
		{
			switch (Tools.expr(current))
			{
				case EField(target, f, _):
					parts.unshift(f);
					current = target;
				case EIdent(id):
					var first:Int = StringTools.fastCodeAt(id, 0);
					if (first < 'a'.code || first > 'z'.code || knownName(id))
						return null;
					parts.unshift(id);
					return parts.join('.');
				default:
					return null;
			}
		}
	}

	/** Si `id` es algo del script (variable, import, campo de `this` o del padre). */
	function knownName(id:String):Bool
	{
		if (locals.get(id) != null || variables.exists(id) || imports.exists(id) || scriptProps.exists(id))
			return true;
		if (thisStack.length > 0 && thisHas(id))
			return true;
		return parent != null && parentFields.exists(id);
	}

	/** La clase más larga del principio de `path` y después sus campos (NOT_FOUND si no hay clase). */
	function resolvePackagePath(path:String):Dynamic
	{
		var parts:Array<String> = path.split('.');
		var count:Int = parts.length;
		while (count > 1)
		{
			var found:Dynamic = getOrImportClass(parts.slice(0, count).join('.'));
			if (found != null)
			{
				var value:Dynamic = found;
				for (i in count...parts.length)
					value = get(value, parts[i]);
				return value;
			}
			count--;
		}
		return NOT_FOUND;
	}

	// ----- cambiar campos del padre sin "game." (y los de `this` en los métodos) -----

	override function assign(e1:Expr, e2:Expr):Dynamic
	{
		switch (Tools.expr(e1))
		{
			case EIdent(id) if (expanded && thisStack.length > 0 && locals.get(id) == null && thisHas(id)):
				return setThis(id, expr(e2));
			case EIdent(id) if (expanded && locals.get(id) == null && scriptProps.exists(id)):
				return setProperty(id, expr(e2));
			case EIdent(id) if (isParentField(id)):
				var value:Dynamic = expr(e2);
				FluxFields.set(parent, id, value);
				return value;
			default:
				return super.assign(e1, e2);
		}
	}

	override function evalAssignOp(op:String, fop:Dynamic->Dynamic->Dynamic, e1:Expr, e2:Expr):Dynamic
	{
		switch (Tools.expr(e1))
		{
			case EIdent(id) if (expanded && thisStack.length > 0 && locals.get(id) == null && thisHas(id)):
				return setThis(id, fop(resolveThis(id), expr(e2)));
			case EIdent(id) if (expanded && locals.get(id) == null && scriptProps.exists(id)):
				return setProperty(id, fop(getProperty(id), expr(e2)));
			case EIdent(id) if (isParentField(id)):
				var value:Dynamic = fop(FluxFields.get(parent, id), expr(e2));
				FluxFields.set(parent, id, value);
				return value;
			default:
				return super.evalAssignOp(op, fop, e1, e2);
		}
	}

	override function increment(e:Expr, prefix:Bool, delta:Int):Dynamic
	{
		switch (Tools.expr(e))
		{
			case EIdent(id) if (expanded && thisStack.length > 0 && locals.get(id) == null && thisHas(id)):
				var old:Dynamic = resolveThis(id);
				var value:Dynamic = old + delta;
				setThis(id, value);
				return prefix ? value : old;
			case EIdent(id) if (expanded && locals.get(id) == null && scriptProps.exists(id)):
				var old:Dynamic = getProperty(id);
				var value:Dynamic = old + delta;
				setProperty(id, value);
				return prefix ? value : old;
			case EIdent(id) if (isParentField(id)):
				var old:Dynamic = FluxFields.get(parent, id);
				var value:Dynamic = old + delta;
				FluxFields.set(parent, id, value);
				return prefix ? value : old;
			case EIdent(id) if (locals.get(id) != null):
				// hscript-iris 1.1 no cambia las variables locales con ++ y -- (`var i = 0; i++;` dejaba 0)
				#if hscriptPos
				curExpr = e;
				#end
				var local = locals.get(id);
				if (local.const == true)
					error(ECustom('No se puede cambiar "$id": es final'));
				var old:Dynamic = local.r;
				local.r = old + delta;
				return prefix ? local.r : old;
			default:
				return super.increment(e, prefix, delta);
		}
	}

	override function makeIterator(v:Dynamic):Iterator<Dynamic>
	{
		if (v == null)
			return [].iterator();
		return super.makeIterator(v);
	}

	/** El iterador de un `for (x in v)` (lo usan los `for` que esperan con task.wait). */
	public function iteratorOf(v:Dynamic):Iterator<Dynamic>
		return makeIterator(v);

	/**
	 * Llama a una función del script desde Haxe. Si la función tira un error, el
	 * intérprete vuelve a como estaba antes de llamarla (hscript solo lo hace dentro de
	 * un try/catch del script) y el error sigue: así pcall, o un callback del engine que
	 * falla en medio de otra función, no le rompen las variables a lo que se estaba ejecutando.
	 */
	public function callProtected(fn:Dynamic, args:Array<Dynamic>):Dynamic
	{
		var oldLocals = locals;
		var oldDepth:Int = depth;
		var oldDeclared:Int = declared.length;
		var oldTry:Bool = inTry;
		var oldThis:Int = thisStack.length;
		running++;
		try
		{
			var result:Dynamic = Reflect.callMethod(null, fn, args != null ? args : []);
			running--;
			return result;
		}
		catch (err:Dynamic)
		{
			running--;
			locals = oldLocals;
			depth = oldDepth;
			if (declared.length > oldDeclared)
				declared.splice(oldDeclared, declared.length - oldDeclared);
			inTry = oldTry;
			if (thisStack.length > oldThis)
				thisStack.splice(oldThis, thisStack.length - oldThis);
			throw err;
		}
	}

	/**
	 * Ejecuta código sin borrar las variables locales de lo que se estaba ejecutando
	 * (importCode, importScript o loadstring desde adentro de una función).
	 */
	public function executeNested(e:Expr):Dynamic
	{
		var oldLocals = locals;
		var oldDepth:Int = depth;
		var oldDeclared = declared;
		var oldThis:Array<FluxThis> = thisStack;
		thisStack = [];
		running++;
		try
		{
			if (expanded)
				declareClasses(e);
			var result:Dynamic = execute(e);
			running--;
			locals = oldLocals;
			depth = oldDepth;
			declared = oldDeclared;
			thisStack = oldThis;
			return result;
		}
		catch (err:Dynamic)
		{
			running--;
			locals = oldLocals;
			depth = oldDepth;
			declared = oldDeclared;
			thisStack = oldThis;
			throw err;
		}
	}

	/**
	 * El cuerpo de una función. Si la llamó Haxe solo (el onComplete de un FlxTween, una señal,
	 * un botón...) y falla, se avisa en vez de cerrar el juego.
	 */
	override function exprReturn(e:Expr):Dynamic
	{
		if (running > 0 || script == null)
			return super.exprReturn(e);
		running++;
		try
		{
			var result:Dynamic = super.exprReturn(e);
			running--;
			return result;
		}
		catch (err:Dynamic)
		{
			running--;
			inTry = false;
			if (script != null)
				script.error('Error en un callback: ' + FluxScript.errorText(err));
			return null;
		}
	}

	override function fcall(o:Dynamic, f:String, args:Array<Dynamic>):Dynamic
	{
		for (entry in usings) // `using StringTools;` y compañía
		{
			var v:Dynamic = entry.call(o, f, args);
			if (v != null)
				return v;
		}
		if (o == null)
			error(EInvalidAccess(f));
		var fn:Dynamic = get(o, f);
		if (fn == null || !Reflect.isFunction(fn))
			error(ECustom('No existe la función "$f" en ${describe(o)}'));
		return call(o, fn, args);
	}

	/** Un nombre corto para los errores (la clase del objeto). */
	public static function describe(o:Dynamic):String
	{
		if (o == null)
			return 'null';
		if (Std.isOfType(o, FluxObject))
			return (cast o : FluxObject).cls.name;
		if (Std.isOfType(o, FluxClass))
			return (cast o : FluxClass).name;
		if (Std.isOfType(o, Class))
			return Type.getClassName(cast o);
		var cls:Class<Dynamic> = Type.getClass(o);
		return cls != null ? Type.getClassName(cls) : Std.string(Type.typeof(o));
	}

	// ------------------------------------------------------------------
	// FluxScript X: clases
	// ------------------------------------------------------------------

	static var NOT_FOUND:Dynamic = {};

	override function get(o:Dynamic, f:String):Dynamic
	{
		if (expanded && o != null)
		{
			if (Std.isOfType(o, FluxSuper))
				return (cast o : FluxSuper).get(f);
			if (Std.isOfType(o, FluxClass))
				return (cast o : FluxClass).getStatic(f);
			var owner:FluxObject = FluxClass.ownerOf(o);
			if (owner != null)
				return owner.get(f);
		}
		if (o == null)
			error(EInvalidAccess(f));
		return FluxFields.get(o, f);
	}

	override function set(o:Dynamic, f:String, v:Dynamic):Dynamic
	{
		if (expanded && o != null)
		{
			if (Std.isOfType(o, FluxClass))
				return (cast o : FluxClass).setStatic(f, v);
			var owner:FluxObject = FluxClass.ownerOf(o);
			if (owner != null)
				return owner.set(f, v);
		}
		if (o == null)
			error(EInvalidAccess(f));
		FluxFields.set(o, f, v);
		return v;
	}

	/** `super(...)` en un constructor. */
	override function call(o:Dynamic, f:Dynamic, args:Array<Dynamic>):Dynamic
	{
		if (expanded && f != null && Std.isOfType(f, FluxSuper))
		{
			(cast f : FluxSuper).construct(args);
			return null;
		}
		return super.call(o, f, args);
	}

	/** `new Clase(...)` con las clases del script. */
	override function cnew(cl:String, args:Array<Dynamic>):Dynamic
	{
		if (expanded)
		{
			var cls:FluxClass = scriptClass(cl);
			if (cls != null)
				return cls.instantiate(args);
		}
		var type:Dynamic = Type.resolveClass(cl);
		if (type == null)
			type = resolve(cl);
		return FluxFields.create(type, args);
	}

	/** La clase del script con ese nombre (`Enemigo` o `modulo.Enemigo`), o null. */
	public function scriptClass(path:String):FluxClass
	{
		if (path == null || path.length == 0)
			return null;
		var parts:Array<String> = path.split('.');
		var first:String = parts.shift();
		var value:Dynamic = null;
		var local = locals.get(first);
		if (local != null)
			value = local.r;
		else if (variables.exists(first))
			value = variables.get(first);
		else if (imports.exists(first))
			value = imports.get(first);
		for (part in parts)
		{
			if (value == null)
				return null;
			value = Std.isOfType(value, FluxClass) ? null : Reflect.field(value, part);
		}
		return Std.isOfType(value, FluxClass) ? cast value : null;
	}

	/** Lo que va después de `extends`: una clase del script o una clase real. */
	public function findType(name:String):Dynamic
	{
		var cls:FluxClass = scriptClass(name);
		if (cls != null)
			return cls;
		var parts:Array<String> = name.split('.');
		if (parts.length == 1)
		{
			var value:Dynamic = variables.exists(name) ? variables.get(name) : imports.get(name);
			if (value != null && Std.isOfType(value, Class))
				return value;
		}
		var found:Dynamic = getOrImportClass(name);
		if (found == null && parts.length == 1)
			found = FluxClasses.find(name);
		return found;
	}

	/** Anota la clase (sin crear sus métodos todavía). */
	public function declareClass(decl:ClassDecl):FluxClass
	{
		var existing:Dynamic = variables.get(decl.name);
		if (existing != null && Std.isOfType(existing, FluxClass) && (cast existing : FluxClass).isFrom(decl))
			return cast existing;
		var cls:FluxClass = new FluxClass(decl, this);
		variables.set(decl.name, cls);
		return cls;
	}

	/** Las clases de este código se pueden usar antes de llegar a ellas (como en Haxe). */
	public function declareClasses(e:Expr):Void
	{
		if (e == null)
			return;
		switch (Tools.expr(e))
		{
			case EBlock(list):
				for (item in list)
					declareClasses(item);
			case EMeta(name, _, inner):
				var decl:ClassDecl = FluxParser.classOf(e);
				if (decl != null)
					declareClass(decl);
				else
					declareClasses(inner);
			default:
		}
	}

	/** La función de un método (sin `this`: se lo pone callWithThis cada vez). */
	public function makeMethod(f:FunctionDecl, name:String):Dynamic
	{
		var saved:Array<FluxThis> = thisStack;
		thisStack = [];
		try
		{
			var fn:Dynamic = expr(wrap(EFunction(f.args, f.expr, null, f.ret), f.expr));
			thisStack = saved;
			return fn;
		}
		catch (err:Dynamic)
		{
			thisStack = saved;
			throw err;
		}
	}

	/** Llama a `fn` con `this` (null en los static) y la clase del método. */
	public function callWithThis(object:FluxObject, cls:FluxClass, fn:Dynamic, args:Array<Dynamic>):Dynamic
	{
		thisStack.push(new FluxThis(object, cls));
		try
		{
			var result:Dynamic = callProtected(fn, args);
			thisStack.pop();
			return result;
		}
		catch (err:Dynamic)
		{
			if (thisStack.length > 0)
				thisStack.pop();
			throw err;
		}
	}

	/** El valor inicial de una variable de una clase, como función (se llama con callWithThis). */
	public function makeInitializer(value:Expr):Dynamic
		return makeMethod({args: [], expr: wrap(EReturn(value), value), ret: null}, 'var');

	/** Lo que es `id` dentro del método de ahora (NOT_FOUND si no es de la clase). */
	function resolveThis(id:String):Dynamic
	{
		var ctx:FluxThis = thisStack[thisStack.length - 1];
		switch (id)
		{
			case 'this':
				return ctx.object != null ? ctx.object.self : ctx.cls;
			case 'super':
				return new FluxSuper(ctx.object, ctx.cls);
			default:
		}
		if (ctx.object != null && ctx.object.has(id))
			return ctx.object.get(id);
		var owner:FluxClass = ctx.cls.staticOwner(id);
		if (owner != null)
			return owner.getStatic(id);
		return NOT_FOUND;
	}

	function thisHas(id:String):Bool
	{
		var ctx:FluxThis = thisStack[thisStack.length - 1];
		if (ctx.object != null && ctx.object.has(id))
			return true;
		return ctx.cls.staticOwner(id) != null;
	}

	function setThis(id:String, value:Dynamic):Dynamic
	{
		var ctx:FluxThis = thisStack[thisStack.length - 1];
		if (ctx.object != null && ctx.object.has(id))
			return ctx.object.set(id, value);
		var owner:FluxClass = ctx.cls.staticOwner(id);
		if (owner != null)
			return owner.setStatic(id, value);
		return value;
	}

	static function hasRest(params:Array<Argument>):Bool
	{
		if (params == null || params.length == 0)
			return false;
		var last:Argument = params[params.length - 1];
		return last.name != null && StringTools.startsWith(last.name, '...');
	}

	static function hasDefaults(params:Array<Argument>):Bool
	{
		if (params != null)
			for (p in params)
				if (p.value != null)
					return true;
		return false;
	}

	/** `function f(a, b = 2)`: al principio de la función, `if (b == null) b = 2;`. */
	static function withDefaults(params:Array<Argument>, body:Expr):Expr
	{
		var list:Array<Expr> = [];
		for (p in params)
			if (p.value != null)
			{
				var name:String = StringTools.startsWith(p.name, '...') ? p.name.substr(3) : p.name;
				var ident:Expr = wrap(EIdent(name), p.value);
				list.push(wrap(EIf(wrap(EBinop('==', ident, wrap(EIdent('null'), p.value)), p.value), wrap(EBinop('=', ident, p.value), p.value)), p.value));
			}
		list.push(body);
		return wrap(EBlock(list), body);
	}

	static function hasSpread(list:Array<Expr>):Bool
	{
		if (list != null)
			for (item in list)
				switch (Tools.expr(item))
				{
					case EMeta(name, _, _) if (name == FluxParser.SPREAD_META):
						return true;
					default:
				}
		return false;
	}

	/** Los valores de una lista de expresiones, con `...lista` puesto en su lugar. */
	function spreadArgs(list:Array<Expr>):Array<Dynamic>
	{
		var values:Array<Dynamic> = [];
		for (item in list)
			switch (Tools.expr(item))
			{
				case EMeta(name, _, inner) if (name == FluxParser.SPREAD_META):
					var source:Dynamic = expr(inner);
					if (source == null)
						continue;
					if (Std.isOfType(source, Array))
					{
						var array:Array<Dynamic> = cast source;
						for (value in array)
							values.push(value);
					}
					else
					{
						var it:Iterator<Dynamic> = makeIterator(source);
						for (value in it)
							values.push(value);
					}
				default:
					values.push(expr(item));
			}
		return values;
	}

	/** `for (clave => valor in x)`: los pares {key, value} de un mapa, una lista (índice => valor) o un objeto. */
	public static function keyValues(value:Dynamic):Array<Dynamic>
	{
		var pairs:Array<Dynamic> = [];
		if (value == null)
			return pairs;
		if (Std.isOfType(value, haxe.Constraints.IMap))
		{
			var map:haxe.Constraints.IMap<Dynamic, Dynamic> = cast value;
			for (key in map.keys())
				pairs.push({key: key, value: map.get(key)});
			return pairs;
		}
		if (Std.isOfType(value, Array))
		{
			var array:Array<Dynamic> = cast value;
			for (i in 0...array.length)
				pairs.push({key: i, value: array[i]});
			return pairs;
		}
		if (Std.isOfType(value, String))
		{
			var text:String = cast value;
			for (i in 0...text.length)
				pairs.push({key: i, value: text.charAt(i)});
			return pairs;
		}
		var it:Dynamic = Reflect.field(value, 'keyValueIterator');
		if (it != null && Reflect.isFunction(it))
		{
			var iterator:Dynamic = Reflect.callMethod(value, it, []);
			while (iterator.hasNext())
				pairs.push(iterator.next());
			return pairs;
		}
		for (field in Reflect.fields(value))
			pairs.push({key: field, value: Reflect.field(value, field)});
		return pairs;
	}

	// ----- propiedades del script: `var x(get, set)` fuera de una clase -----

	function declareProperty(args:Array<Expr>, inner:Expr):Void
	{
		var accessors:Array<String> = [];
		for (arg in args)
			switch (Tools.expr(arg))
			{
				case EConst(CString(s)):
					accessors.push(s);
				default:
					accessors.push('default');
			}
		switch (Tools.expr(inner))
		{
			case EVar(name, t, value, _):
				scriptProps.set(name, accessors);
				var initial:Dynamic = value != null ? expr(value) : null;
				if (value != null && t != null)
					checkType(initial, t, 'La propiedad "$name"');
				if (value != null || !variables.exists(name))
					variables.set(name, initial);
			default:
		}
	}

	function getProperty(id:String):Dynamic
	{
		var accessors:Array<String> = scriptProps.get(id);
		if (accessors[0] == 'get' && !propAccessing.exists(id))
			return accessor(id, 'get_' + id, []);
		return variables.get(id);
	}

	function setProperty(id:String, value:Dynamic):Dynamic
	{
		var accessors:Array<String> = scriptProps.get(id);
		if (accessors[1] == 'set' && !propAccessing.exists(id))
			return accessor(id, 'set_' + id, [value]);
		if ((accessors[1] == 'never' || accessors[1] == 'null') && !propAccessing.exists(id))
			error(ECustom('No se puede cambiar la propiedad "$id"'));
		variables.set(id, value);
		return value;
	}

	function accessor(id:String, fnName:String, args:Array<Dynamic>):Dynamic
	{
		var fn:Dynamic = variables.get(fnName);
		if (fn == null || !Reflect.isFunction(fn))
			error(ECustom('La propiedad "$id" necesita la función $fnName'));
		propAccessing.set(id, true);
		try
		{
			var result:Dynamic = callProtected(fn, args);
			propAccessing.remove(id);
			return result;
		}
		catch (err:Dynamic)
		{
			propAccessing.remove(id);
			throw err;
		}
	}

	// ----- import de campos static y de clases de otros .fluxx -----

	/** `import Reflect.getProperty;` y `import enemigos.Jefe;` (la clase de enemigos/Jefe.fluxx). */
	function importExtra(path:String, alias:String):Bool
	{
		var dot:Int = path.lastIndexOf('.');
		if (dot > 0)
		{
			var owner:Dynamic = getOrImportClass(path.substr(0, dot));
			var field:String = path.substr(dot + 1);
			if (owner != null && (Reflect.hasField(owner, field) || Reflect.getProperty(owner, field) != null))
			{
				imports.set(alias != null ? alias : field, Reflect.getProperty(owner, field));
				return true;
			}
		}
		if (script == null)
			return false;
		var cls:FluxClass = null;
		try
		{
			cls = FluxLib.importClass(script, path);
		}
		catch (err:Dynamic)
		{
			if (warningHandler != null)
				warningHandler('import $path: ' + FluxScript.errorText(err));
			return true;
		}
		if (cls == null)
			return false;
		imports.set(path.substr(dot + 1), cls);
		if (alias != null)
			imports.set(alias, cls);
		return true;
	}

	// ----- tipos (como SScript) -----

	/** Si `value` no es del tipo `t`, un error (`what` dice qué es: 'La variable "x"'). */
	public function checkType(value:Dynamic, t:CType, what:String):Void
	{
		var expected:String = typeMismatch(value, t);
		if (expected != null)
			error(ECustom('$what es $expected y recibió ${FluxClass.typeLabel(value)}'));
	}

	/** null si `value` puede ser de tipo `t` (o no se sabe), o el nombre del tipo si no es. */
	function typeMismatch(value:Dynamic, t:CType):String
	{
		if (value == null || t == null)
			return null;
		switch (t)
		{
			case CTParent(inner):
				return typeMismatch(value, inner);
			case CTPath(path):
				var name:String = path.pack.length == 0 ? path.name : path.pack.join('.') + '.' + path.name;
				switch (name)
				{
					case 'Null':
						return path.params != null && path.params.length == 1 ? typeMismatch(value, path.params[0]) : null;
					case 'Int':
						return Std.isOfType(value, Int) ? null : 'Int';
					case 'Float':
						return Std.isOfType(value, Float) ? null : 'Float';
					case 'String':
						return Std.isOfType(value, String) ? null : 'String';
					case 'Bool':
						return Std.isOfType(value, Bool) ? null : 'Bool';
					case 'Array':
						return Std.isOfType(value, Array) ? null : 'Array';
					case 'Function':
						return Reflect.isFunction(value) ? null : 'Function';
					case 'Map' | 'haxe.ds.Map' | 'StringMap' | 'IntMap' | 'ObjectMap' | 'haxe.ds.StringMap' | 'haxe.ds.IntMap' | 'haxe.ds.ObjectMap':
						return Std.isOfType(value, haxe.Constraints.IMap) ? null : name;
					case 'Dynamic' | 'Any' | 'Void' | 'Class' | 'Enum' | 'EnumValue':
						return null;
					default:
				}
				var found:Dynamic = null;
				try
				{
					found = findType(name);
				}
				catch (err:Dynamic) {}
				if (found == null)
					return null;
				if (Std.isOfType(found, FluxClass))
					return FluxClass.isOf(value, found) ? null : (cast found : FluxClass).name;
				if (Std.isOfType(found, Class))
				{
					// solo con objetos: los abstracts (FlxColor, FlxPoint...) no se revisan
					var className:String = Type.getClassName(cast found);
					if (className == null || className.indexOf('_Impl_') >= 0)
						return null;
					switch (Type.typeof(value))
					{
						case TClass(_):
							return FluxClass.isOf(value, found) ? null : name;
						default:
							return null;
					}
				}
				return null;
			default:
				return null;
		}
	}

	/**
	 * Una función dentro de un método (sigue teniendo el `this` del método aunque se llame
	 * después, como un callback), con valores por defecto o con `...resto`.
	 */
	function makeFunction(e:Expr, params:Array<Argument>, body:Expr, name:String, ret:CType):Dynamic
	{
		if (hasDefaults(params))
			body = withDefaults(params, body);
		var rest:Bool = hasRest(params);
		var fixed:Array<Argument> = params;
		if (rest)
		{
			fixed = params.copy();
			var last:Argument = fixed.pop();
			fixed.push({name: last.name.substr(3), t: last.t, opt: true});
		}
		// con nombre dentro de otra función: la variable antes, así se puede llamar a sí misma
		var ref:LocalVar = null;
		if (name != null && depth > 0)
		{
			declared.push({n: name, old: locals.get(name)});
			ref = {r: null, const: false};
			locals.set(name, ref);
		}
		var inner:Dynamic = super.expr(wrap(EFunction(fixed, body, null, ret), e));
		var fn:Dynamic = inner;
		if (rest)
		{
			var count:Int = fixed.length;
			var target:Dynamic = inner;
			fn = Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic {
				var list:Array<Dynamic> = args.slice(0, count - 1);
				while (list.length < count - 1)
					list.push(null);
				list.push(args.length > count - 1 ? args.slice(count - 1) : []);
				return Reflect.callMethod(null, target, list);
			});
		}
		if (thisStack.length > 0)
		{
			var ctx:FluxThis = thisStack[thisStack.length - 1];
			var target:Dynamic = fn;
			var me:FluxInterp = this;
			fn = Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic {
				me.thisStack.push(ctx);
				try
				{
					var result:Dynamic = Reflect.callMethod(null, target, args);
					me.thisStack.pop();
					return result;
				}
				catch (err:Dynamic)
				{
					if (me.thisStack.length > 0)
						me.thisStack.pop();
					throw err;
				}
			});
		}
		if (name != null)
		{
			if (ref != null)
				ref.r = fn;
			else
				variables.set(name, fn);
		}
		return fn;
	}

	/** Una expresión nueva en el lugar de `at` (para los errores). */
	static function wrap(def:ExprDef, at:Expr):Expr
	{
		#if hscriptPos
		return {
			e: def,
			pmin: at != null ? at.pmin : 0,
			pmax: at != null ? at.pmax : 0,
			origin: at != null ? at.origin : 'FluxScript',
			line: at != null ? at.line : 0
		};
		#else
		return def;
		#end
	}
}
