package fluxscript;

import crowplexus.hscript.Expr;
import crowplexus.hscript.Parser;
import crowplexus.hscript.Tools;

/**
 * El parser de HScript (hscript-iris) con un arreglo: un `#else` o un `#if` falso
 * que termina justo al final del archivo ya no lee más allá del final.
 *
 * En FluxScript X (`expanded`, los `.fluxx`) además lee, como RuleScript y SScript:
 *  - `class Nombre extends Otra { ... }` con variables, propiedades (`var x(get, set)`),
 *    métodos, `static`, `override`, `public`/`private`/`inline`/`dynamic`/`final`,
 *    `abstract class` y `abstract function`;
 *  - `interface` (se ignora);
 *  - `valor is Tipo`, `cast(valor, Tipo)`, `cast valor` y `untyped valor`;
 *  - `function f(a, b = 2, ...resto)`: valores por defecto y los argumentos de más en una lista;
 *  - `f(...lista)` y `[...a, ...b]`: una lista como argumentos (o dentro de otra lista);
 *  - `for (clave => valor in mapa)`;
 *  - `var x(get, set)` fuera de las clases (propiedades del script);
 *  - `import a.b.Clase in Otra` y `import Clase.campoStatic`.
 */
class FluxParser extends Parser
{
	/** La marca de una clase del script en el código leído (la lee FluxInterp). */
	public static inline var CLASS_META:String = ':fluxClass';

	/** La marca de una propiedad del script (`var x(get, set)` fuera de una clase). */
	public static inline var PROP_META:String = ':fluxProp';

	/** La marca de `...lista` en los argumentos o en una lista. */
	public static inline var SPREAD_META:String = ':fluxSpread';

	/** La función de `valor is Tipo` (la pone FluxScript en los scripts expandidos). */
	public static inline var IS_FUNCTION:String = '__fluxIs';

	/** La función de `cast(valor, Tipo)`. */
	public static inline var CAST_FUNCTION:String = '__fluxCast';

	/** La función de `for (clave => valor in x)`: los pares {key, value} de x. */
	public static inline var KV_FUNCTION:String = '__fluxKV';

	/** FluxScript X: clases, `is` y `...resto`. */
	public var expanded:Bool = false;

	override function skipTokens()
	{
		var spos = preprocStack.length - 1;
		var obj = preprocStack[spos];
		var pos = readPos;
		while (true)
		{
			var tk = token();
			if (tk == TEof)
			{
				if (preprocStack.length != 0)
					error(EInvalidPreprocessor("Unclosed"), pos, pos);
				push(tk); // el fin del archivo sigue ahí para el que llamó
				break;
			}
			if (preprocStack[spos] != obj)
			{
				push(tk);
				break;
			}
		}
	}

	/** La declaración de una clase que guarda `e` (null si `e` no es una clase). */
	public static function classOf(e:Expr):ClassDecl
	{
		if (e == null)
			return null;
		switch (Tools.expr(e))
		{
			case EMeta(name, args, _) if (name == CLASS_META && args != null && args.length == 1):
				switch (Tools.expr(args[0]))
				{
					case EDirectValue(value):
						return value;
					default:
				}
			default:
		}
		return null;
	}

	override function parseStructure(id:String):Expr
	{
		if (expanded)
		{
			switch (id)
			{
				case 'class':
					return parseClass();
				case 'private' | 'final' | 'extern' | 'abstract':
					// `private class`, `final class`, `abstract class`
					var tk = token();
					switch (tk)
					{
						case TId('class'):
							return parseClass();
						default:
							push(tk);
					}
				case 'interface':
					return skipInterface();
				case 'for':
					return parseFor();
				case 'import':
					return parseImport();
				case 'var':
					var prop:Expr = parseProperty();
					if (prop != null)
						return prop;
				case 'cast':
					return parseCast();
				case 'untyped':
					return parseExpr();
				default:
			}
		}
		return super.parseStructure(id);
	}

	/** `class Nombre extends Otra implements Algo { campos }`. */
	function parseClass():Expr
	{
		var p1:Int = tokenMin;
		var name:String = getIdent();
		var params = parseParams();
		var extend:CType = null;
		var implement:Array<CType> = [];
		while (true)
		{
			var t = token();
			switch (t)
			{
				case TId('extends'):
					extend = parseType();
				case TId('implements'):
					implement.push(parseType());
				default:
					push(t);
					break;
			}
		}
		var fields:Array<FieldDecl> = [];
		ensure(TBrOpen);
		while (!maybe(TBrClose))
		{
			if (maybe(TSemicolon))
				continue;
			var field:FieldDecl = parseClassField();
			if (field != null)
				fields.push(field);
		}
		var decl:ClassDecl = {
			name: name,
			params: params,
			meta: [],
			isPrivate: false,
			extend: extend,
			implement: implement,
			fields: fields,
			isExtern: false
		};
		#if hscriptPos
		return mk(EMeta(CLASS_META, [mk(EDirectValue(decl), p1)], mk(EBlock([]), p1)), p1);
		#else
		return mk(EMeta(CLASS_META, [mk(EDirectValue(decl))], mk(EBlock([]))));
		#end
	}

	/**
	 * Un campo de una clase (como parseField de hscript, con `dynamic`, `final function`,
	 * `abstract function` y `;` después de un método). Un método `abstract` no tiene
	 * cuerpo: devuelve null.
	 */
	function parseClassField():FieldDecl
	{
		var meta = parseMetadata();
		var access:Array<FieldAccess> = [];
		var isAbstract:Bool = false;
		while (true)
		{
			var id:String = getIdent();
			switch (id)
			{
				case 'override':
					access.push(AOverride);
				case 'public':
					access.push(APublic);
				case 'private':
					access.push(APrivate);
				case 'inline':
					access.push(AInline);
				case 'static':
					access.push(AStatic);
				case 'macro':
					access.push(AMacro);
				case 'dynamic' | 'extern' | 'overload':
				case 'abstract':
					isAbstract = true;
				case 'final':
					var tk = token();
					switch (tk)
					{
						case TId('function'):
							push(tk);
						default:
							push(tk);
							return parseVarField(meta, access);
					}
				case 'function':
					var name:String = getIdent();
					if (isAbstract)
					{
						// `abstract function f(a:Int):Void;` sin cuerpo: la hace la clase hija
						ensure(TPOpen);
						parseFunctionArgs();
						if (maybe(TDoubleDot))
							parseType();
						maybe(TSemicolon);
						return null;
					}
					var inf = parseFunctionDecl();
					maybe(TSemicolon);
					return {
						name: name,
						meta: meta,
						access: access,
						kind: KFunction({args: inf.args, expr: inf.body, ret: inf.ret})
					};
				case 'var':
					return parseVarField(meta, access);
				default:
					unexpected(TId(id));
					return null;
			}
		}
		return null;
	}

	function parseVarField(meta:Metadata, access:Array<FieldAccess>):FieldDecl
	{
		var name:String = getIdent();
		var get:String = null, set:String = null;
		if (maybe(TPOpen))
		{
			get = getIdent();
			ensure(TComma);
			set = getIdent();
			ensure(TPClose);
		}
		var type:CType = maybe(TDoubleDot) ? parseType() : null;
		var value:Expr = maybe(TOp("=")) ? parseExpr() : null;
		if (value != null)
		{
			if (isBlock(value))
				maybe(TSemicolon);
			else
				ensure(TSemicolon);
		}
		else if (type != null && type.match(CTAnon(_)))
			maybe(TSemicolon);
		else
			ensure(TSemicolon);
		return {
			name: name,
			meta: meta,
			access: access,
			kind: KVar({get: get, set: set, type: type, expr: value})
		};
	}

	/** `interface Nombre { ... }`: no hace nada en el script. */
	function skipInterface():Expr
	{
		getIdent();
		parseParams();
		while (true)
		{
			var t = token();
			switch (t)
			{
				case TId('extends'):
					parseType();
				case TComma:
				default:
					push(t);
					break;
			}
		}
		ensure(TBrOpen);
		var level:Int = 1;
		while (level > 0)
		{
			var t = token();
			switch (t)
			{
				case TBrOpen:
					level++;
				case TBrClose:
					level--;
				case TEof:
					unexpected(t);
					break;
				default:
			}
		}
		return mk(EIgnore(true));
	}

	/** `valor is Tipo` -> `__fluxIs(valor, Tipo)`. */
	override function parseExprNext(e1:Expr)
	{
		if (expanded)
		{
			var tk = token();
			switch (tk)
			{
				case TId('is'):
					var t:CType = parseType();
					var target:Expr = typeExpr(t, e1);
					return parseExprNext(mk(ECall(mk(EIdent(IS_FUNCTION), pmin(e1), pmax(e1)), [e1, target]), pmin(e1)));
				default:
					push(tk);
			}
		}
		return super.parseExprNext(e1);
	}

	/** `cast(valor, Tipo)` (revisa el tipo), `cast(valor)` y `cast valor` (no revisan nada). */
	function parseCast():Expr
	{
		var p1:Int = tokenMin;
		var tk = token();
		if (tk != TPOpen)
		{
			push(tk);
			return parseExpr();
		}
		var value:Expr = parseExpr();
		tk = token();
		switch (tk)
		{
			case TComma:
				var t:CType = parseType();
				ensure(TPClose);
				return mk(ECall(mk(EIdent(CAST_FUNCTION), p1, p1), [value, typeExpr(t, value)]), p1, tokenMax);
			case TPClose:
				return mk(EParent(value), p1, tokenMax);
			default:
				unexpected(tk);
				return null;
		}
	}

	/** `for (x in lista)` y `for (clave => valor in mapa)`. */
	function parseFor():Expr
	{
		var p1:Int = tokenMin;
		ensure(TPOpen);
		var first:String = getIdent();
		var second:String = null;
		if (maybe(TOp('=>')))
			second = getIdent();
		ensureToken(TId('in'));
		var it:Expr = parseExpr();
		ensure(TPClose);
		var body:Expr = parseExpr();
		if (second == null)
			return mk(EFor(first, it, body), p1, pmax(body));
		// for (k => v in x) -> for (par in __fluxKV(x)) { var k = par.key; var v = par.value; ... }
		var pairName:String = '__fluxPair_' + first;
		var pair:Expr = mk(EIdent(pairName), p1, p1);
		var block:Expr = mk(EBlock([
			mk(EVar(first, null, mk(EField(pair, 'key', false), p1, p1)), p1, p1),
			mk(EVar(second, null, mk(EField(pair, 'value', false), p1, p1)), p1, p1),
			body
		]), pmin(body), pmax(body));
		return mk(EFor(pairName, mk(ECall(mk(EIdent(KV_FUNCTION), pmin(it), pmin(it)), [it]), pmin(it), pmax(it)), block), p1, pmax(body));
	}

	/** `import a.b.Clase;`, `import a.b.*;`, `import a.b.Clase as Otra;` y `import a.b.Clase in Otra;`. */
	function parseImport():Expr
	{
		var p1:Int = tokenMin;
		var path:Array<String> = [getIdent()];
		while (true)
		{
			var t = token();
			if (t != TDot)
			{
				push(t);
				break;
			}
			t = token();
			switch (t)
			{
				case TOp('*'): // `import flixel.*;` (no hace falta: las clases se usan sin import)
				case TId(id):
					path.push(id);
				default:
					unexpected(t);
			}
		}
		var alias:String = null;
		if (maybe(TId('as')) || maybe(TId('in')))
			alias = getIdent();
		return mk(EImport(path.join('.'), alias), p1, tokenMax);
	}

	/** `var x(get, set):Tipo = valor;` fuera de una clase (null si es un `var` normal). */
	function parseProperty():Expr
	{
		var p1:Int = tokenMin;
		var nameToken = token();
		var name:String = switch (nameToken)
		{
			case TId(id): id;
			default: null;
		}
		if (name == null)
		{
			push(nameToken);
			return null;
		}
		var next = token();
		if (next != TPOpen)
		{
			push(next);
			push(nameToken);
			return null;
		}
		var get:String = getIdent();
		ensure(TComma);
		var set:String = getIdent();
		ensure(TPClose);
		var type:CType = maybe(TDoubleDot) ? parseType() : null;
		var value:Expr = maybe(TOp('=')) ? parseExpr() : null;
		return mk(EMeta(PROP_META, [mk(EConst(CString(get)), p1, p1), mk(EConst(CString(set)), p1, p1)], mk(EVar(name, type, value), p1, tokenMax)), p1,
			tokenMax);
	}

	/** `...lista` (en los argumentos de una llamada o dentro de una lista). */
	override function parseExpr()
	{
		if (expanded)
		{
			var tk = token();
			if (Type.enumEq(tk, TOp('...')))
			{
				var p1:Int = tokenMin;
				var e:Expr = parseExpr();
				return mk(EMeta(SPREAD_META, [], e), p1, pmax(e));
			}
			push(tk);
		}
		return super.parseExpr();
	}

	/** El tipo `a.b.Clase` como expresión (para `is`). */
	function typeExpr(t:CType, at:Expr):Expr
	{
		var path:Array<String> = switch (t)
		{
			case CTPath(tp): tp.pack.concat([tp.name]);
			case CTParent(inner): return typeExpr(inner, at);
			default: null;
		}
		if (path == null || path.length == 0)
		{
			error(ECustom('`is` necesita el nombre de una clase'), pmin(at), pmax(at));
			return null;
		}
		var e:Expr = mk(EIdent(path.shift()), pmin(at), pmax(at));
		while (path.length > 0)
			e = mk(EField(e, path.shift(), false), pmin(at), pmax(at));
		return e;
	}

	/** Los argumentos de una función, con valores por defecto y `...resto` al final en FluxScript X. */
	override function parseFunctionArgs()
	{
		if (!expanded)
			return super.parseFunctionArgs();
		var args:Array<Argument> = new Array();
		var tk = token();
		if (tk != TPClose)
		{
			var done:Bool = false;
			while (!done)
			{
				var name:String = null, opt:Bool = false, rest:Bool = false;
				switch (tk)
				{
					case TQuestion:
						opt = true;
						tk = token();
					case TOp('...'):
						rest = true;
						tk = token();
					default:
				}
				switch (tk)
				{
					case TId(id):
						name = id;
					default:
						unexpected(tk);
						break;
				}
				var arg:Argument = {name: rest ? '...' + name : name};
				args.push(arg);
				if (opt || rest)
					arg.opt = true;
				if (allowTypes)
				{
					if (maybe(TDoubleDot))
						arg.t = parseType();
					if (maybe(TOp("=")))
					{
						arg.value = parseExpr(); // el valor por defecto lo pone FluxInterp
						arg.opt = true;
					}
				}
				tk = token();
				switch (tk)
				{
					case TComma:
						tk = token();
					case TPClose:
						done = true;
					default:
						unexpected(tk);
				}
			}
		}
		return args;
	}
}
