import fluxscript.FluxClass;
import fluxscript.FluxScript;
import fluxscript.FluxTasks;

/** Pruebas de FluxScript X (los `.fluxx`): clases, propiedades, `is`, `cast`, `...` y lo de RuleScript y SScript. */
class TestClases
{
	static var check:(Bool, String) -> Void;
	static var errors:Array<String> = [];
	static var warnings:Array<String> = [];

	static function make(code:String, ?parent:Dynamic, ?name:String = 'prueba.fluxx'):FluxScript
	{
		var s:FluxScript = new FluxScript(code, name, parent);
		s.onError = function(message) errors.push(message);
		s.onWarning = function(message) warnings.push(message);
		return s;
	}

	static function clean():Void
	{
		errors.resize(0);
		warnings.resize(0);
	}

	static function step(times:Int = 1, seconds:Float = 0.1):Void
		for (i in 0...times)
			FluxTasks.update(seconds);

	public static function run(checkFn:(Bool, String) -> Void):Void
	{
		check = checkFn;
		var keep:Array<Dynamic> = [demo.Contador, demo.Bicho, demo.Bicho.BichoHost];
		FluxClass.registerHost('demo.Bicho', function(args:Array<Dynamic>):FluxHost return new demo.Bicho.BichoHost(args));

		// la extensión decide
		check(make('').expanded && make('', null, 'x.fluxgx').expanded && !make('', null, 'x.flux').expanded, 'expanded por la extensión');
		clean();
		var plain:FluxScript = make('class A {}', null, 'normal.flux');
		check(!plain.execute() && errors.length == 1, 'un .flux normal no tiene clases: ' + errors);

		// una clase con campos, constructor, métodos y toString
		clean();
		var s:FluxScript = make("
			class Punto {
				public var x:Float = 0;
				public var y:Float = 0;
				var nombre = 'p';
				public function new(x:Float, y:Float) {
					this.x = x;
					this.y = y;
				}
				public function largo():Float return Math.sqrt(x * x + y * y);
				public function mover(dx, dy) { x += dx; this.y += dy; return this; }
				public function toString() return 'Punto($x, $y)';
			}
			var p = new Punto(3, 4);
			largo = p.largo();
			p.mover(1, 1).mover(1, 1);
			texto = '' + p;
			px = p.x;
			p.y = 10;
			py = p.y;
			var mover = p.mover;
			mover(0, 5);
			py2 = p.y;
			esPunto = p is Punto;
		");
		check(s.execute(), 'clase básica carga: ' + errors);
		check(s.get('largo') == 5, 'método: ' + s.get('largo'));
		check(s.get('texto') == 'Punto(5, 6)', 'this, += en campos y toString: ' + s.get('texto'));
		check(s.get('px') == 5 && s.get('py') == 10 && s.get('py2') == 15, 'campos desde afuera y método guardado en una variable');
		check(s.get('esPunto') == true, 'is con una clase del script');

		// herencia entre clases del script, super y override
		clean();
		s = make("
			var log = [];
			class Animal {
				public var nombre:String;
				public var patas = 4;
				public function new(nombre:String) { this.nombre = nombre; log.push('animal ' + nombre); }
				public function hablar() return '...';
				public function presentar() return nombre + ' dice ' + hablar();
			}
			class Perro extends Animal {
				public var raza = 'quiltro';
				public function new(nombre) { super(nombre); log.push('perro'); }
				override public function hablar() return 'guau';
			}
			class Cachorro extends Perro {
				override function hablar() return super.hablar() + ' (bajito)';
			}
			var c = new Cachorro('rocky');
			a = c.presentar();
			b = c.patas + ' ' + c.raza;
			d = (c is Perro) && (c is Animal) && Std.isOfType(c, Animal) && !(new Animal('x') is Perro);
			e = log.join(',');
		");
		check(s.execute(), 'herencia carga: ' + errors);
		check(s.get('a') == 'rocky dice guau (bajito)', 'override y super.metodo: ' + s.get('a'));
		check(s.get('b') == '4 quiltro', 'campos de los padres: ' + s.get('b'));
		check(s.get('d') == true, 'is / Std.isOfType con herencia');
		check(s.get('e') == 'animal rocky,perro,animal x', 'super(...) y el constructor del padre: ' + s.get('e'));

		// static
		clean();
		s = make("
			class Contador {
				public static var cuantos:Int = 0;
				static var nombres = [];
				public static final MAX = 3;
				public var id:Int;
				public function new(n) { cuantos++; id = cuantos; nombres.push(n); }
				public static function lista() return nombres.join('-');
				public static function crear(n) return new Contador(n);
			}
			Contador.crear('a');
			var b = new Contador('b');
			a = Contador.cuantos + ' ' + b.id + ' ' + Contador.lista() + ' ' + Contador.MAX;
			Contador.cuantos = 10;
			c = Contador.cuantos;
		");
		check(s.execute(), 'static carga: ' + errors);
		check(s.get('a') == '2 2 a-b 3', 'static var/function: ' + s.get('a'));
		check(s.get('c') == 10, 'cambiar un static desde afuera');

		// propiedades en una clase
		clean();
		s = make("
			class Vida {
				public var valor(default, set):Float = 1;
				public var porcentaje(get, never):Float;
				public var muerto = false;
				public function new() {}
				function set_valor(v:Float) {
					if (v <= 0) { v = 0; muerto = true; }
					return valor = v;
				}
				function get_porcentaje() return valor * 100;
			}
			var v = new Vida();
			v.valor = 0.5;
			a = v.porcentaje;
			v.valor -= 1;
			b = v.valor + ' ' + v.muerto;
		");
		check(s.execute(), 'propiedades carga: ' + errors);
		check(s.get('a') == 50, 'get_: ' + s.get('a'));
		check(s.get('b') == '0 true', 'set_ (también con -=): ' + s.get('b'));

		// las clases se pueden usar antes de llegar a ellas y ven las variables de afuera
		clean();
		s = make("
			var base = 10;
			a = new Despues().valor();
			class Despues { public function new() {} public function valor() return base + 1; }
			b = new Despues().valor();
		");
		check(s.execute(), 'clase antes de declararla: ' + errors);
		check(s.get('b') == 11, 'el método ve las variables de afuera: ' + s.get('b'));

		// funciones dentro de métodos (callbacks) siguen teniendo `this`; task.wait en un método
		clean();
		s = make("
			class Bomba {
				public var tiempo = 0;
				public var exploto = false;
				var avisos = [];
				public function new() {}
				public function prender() {
					on('tick', function() tiempo++);
					task.delay(0.15, function() { exploto = true; avisos.push('boom'); });
				}
				public function esperar() {
					task.wait(0.25);
					avisos.push('después');
					return avisos.length;
				}
				public function textoAvisos() return avisos.join(',');
				public function contar(n) {
					function sumar(i) return i <= 0 ? 0 : i + sumar(i - 1);
					return sumar(n);
				}
			}
			bomba = new Bomba();
			bomba.prender();
			bomba.esperar();
		");
		check(s.execute(), 'callbacks carga: ' + errors);
		s.call('onTick');
		s.call('tick');
		var bomba:Dynamic = s.get('bomba');
		var obj:FluxObject = FluxClass.ownerOf(bomba);
		check(obj != null && obj.get('tiempo') == 2, 'on() dentro de un método usa el this del objeto');
		step(2);
		check(obj.get('exploto') == true, 'task.delay dentro de un método');
		step(2);
		check(obj.call('textoAvisos') == 'boom,después', 'task.wait dentro de un método: ' + obj.call('textoAvisos') + ' ' + errors);
		check(obj.call('contar', [4]) == 10, 'función con nombre que se llama a sí misma dentro de un método');

		// heredar de una clase real sin FluxHost
		clean();
		s = make("
			class MiContador extends demo.Contador {
				public var extra = 'x';
				public function new() { super(5); }
				public function doble() { sumar(total); return total; }
				override function sumar(n) { total += n * 10; return total; }
			}
			var c = new MiContador();
			esReal = Std.isOfType(c, demo.Contador) && c is MiContador;
			a = c.doble();
			b = c.extra;
			c.total = 1;
			t = c.total;
		");
		check(s.execute(), 'clase real sin FluxHost carga: ' + errors);
		check(s.get('esReal') == true, 'new devuelve el objeto real');
		check(s.get('a') == 55, 'el script llama a su propio sumar: ' + s.get('a'));
		check(s.get('b') == 'x' && s.get('t') == 1, 'campos del script y de la clase real');
		check(warnings.length == 1 && warnings[0].indexOf('sumar') >= 0, 'aviso: el juego no llama al override sin FluxHost: ' + warnings);

		// heredar de una clase real con FluxHost: el "engine" llama a los métodos del script
		clean();
		s = make("
			class Grillo extends demo.Bicho {
				public var vueltas = 0;
				public function new(x) { super(x * 2); }
				override function update(dt:Float) {
					super.update(dt);
					vueltas++;
					if (vueltas == 3) throw 'falla a propósito';
				}
				override function nombre() return 'grillo ' + super.nombre();
			}
			grillo = new Grillo(4);
		");
		check(s.execute(), 'clase real con FluxHost carga: ' + errors);
		var bicho:demo.Bicho = s.get('grillo');
		check(Std.isOfType(bicho, demo.Bicho.BichoHost) && bicho.x == 8, 'el objeto real es el FluxHost y super(x) le llegó');
		bicho.update(0.1);
		bicho.update(0.1);
		check(bicho.pasos == 2 && FluxClass.ownerOf(bicho).get('vueltas') == 2, 'el engine llama al update del script y super.update');
		check(bicho.nombre() == 'grillo bicho', 'el engine llama a nombre() del script: ' + bicho.nombre());
		bicho.update(0.1);
		check(errors.length == 1 && errors[0].indexOf('Grillo.update') >= 0, 'un error en un método del engine se avisa: ' + errors);
		bicho.update(0.1);
		check(bicho.pasos == 4, 'después del error el juego sigue llamando');

		// clases de otros .fluxx: require e import
		clean();
		sys.FileSystem.createDirectory('/tmp/fluxx_prueba/enemigos');
		sys.io.File.saveContent('/tmp/fluxx_prueba/enemigos/Jefe.fluxx', "
			class Jefe {
				public var vida = 100;
				public function new(v) { vida = v; }
				public function golpe(n) { vida -= n; return vida; }
			}
		");
		s = make("
			import enemigos.Jefe;
			var j = new Jefe(50);
			a = j.golpe(10);
			var mod = require('enemigos/Jefe');
			b = new mod.Jefe(5).golpe(1);
			mismo = mod.Jefe == Jefe;
			class JefeFinal extends Jefe {
				public function new() super(1000);
				override function golpe(n) return super.golpe(n * 2);
			}
			c = new JefeFinal().golpe(50);
		", null, '/tmp/fluxx_prueba/main.fluxx');
		check(s.execute(), 'import y require de clases: ' + errors + warnings);
		check(s.get('a') == 40 && s.get('b') == 4, 'import enemigos.Jefe y require: ${s.get('a')} ${s.get('b')}');
		check(s.get('mismo') == true && s.get('c') == 900, 'la misma clase y heredar de una clase de otro archivo');

		// is, cast, tipos (como SScript)
		clean();
		s = make("
			a = (5 is Int) && (5.5 is Float) && !(5.5 is Int) && ('x' is String) && ([1] is Array) && !(null is String);
			b = cast(3, Float) + cast 2;
			var n:Int = 4;
			var f:Float = 1;
			var t:String = null;
			var o:demo.Contador = new demo.Contador(1);
			c = n + f;
		");
		check(s.execute(), 'is, cast y tipos bien: ' + errors);
		check(s.get('a') == true && s.get('b') == 5 && s.get('c') == 5, 'is y cast');
		for (bad in ["var n:Int = 1.5;", "var t:String = 5;", "var c:demo.Contador = 'x';", "x = cast('hola', Int);", "class A { public var n:Int = 'x'; public function new() {} } new A();"])
		{
			clean();
			check(!make(bad).execute() && errors.length == 1, 'error de tipo: $bad -> $errors');
		}
		clean();
		check(make("var c:FlxColorDeMentira = 5; var g:Dynamic = 'x'; var a:Array<Int> = [1];").execute(), 'tipos que no se conocen no se revisan: ' + errors);

		// argumentos: valores por defecto, ...resto y ...lista
		clean();
		s = make("
			function f(a, b = 2, ?c) return a + b + (c == null ? 0 : c);
			a = f(1) + ' ' + f(1, 5) + ' ' + f(1, 5, 10);
			function g(primero, ...resto) return primero + ':' + resto.join(',');
			b = g('x') + ' ' + g('x', 1, 2) + ' ' + g(...['y', 3, 4]);
			var lista = [2, 3];
			c = [1, ...lista, 4, ...[5]];
			d = Math.max(...lista);
			var l = (x, y) -> x * y;
			e = l(...lista);
			class K { public var v; public function new(a = 'def', ...r) v = a + r.length; }
			k = new K().v + ' ' + new K(...['z', 1, 2]).v;
		");
		check(s.execute(), 'argumentos carga: ' + errors);
		check(s.get('a') == '3 6 16', 'valores por defecto: ' + s.get('a'));
		check(s.get('b') == 'x: x:1,2 y:3,4', '...resto: ' + s.get('b'));
		check(Std.string(s.get('c')) == '[1,2,3,4,5]' && s.get('d') == 3 && s.get('e') == 6, '...lista en listas y llamadas');
		check(s.get('k') == 'def0 z2', '...lista con new y valores por defecto en un constructor: ' + s.get('k'));

		// for (k => v in x), propiedades del script, import de un campo static, import in
		clean();
		s = make("
			import StringTools.trim;
			import StringTools.replace in cambiar;
			import haxe.ds.StringMap in Mapa;
			var m = new Mapa();
			m.set('a', 1);
			var suma = 0;
			var claves = '';
			for (k => v in m) { claves += k; suma += v; }
			for (i => x in [10, 20]) suma += i * x;
			for (k => v in {uno: 1}) claves += k + v;
			a = suma + ' ' + claves;
			b = cambiar(trim('  hola  '), 'o', '0');
			var _vida = 1.0;
			var vida(get, set):Float;
			function get_vida() return _vida * 100;
			function set_vida(v) { _vida = Math.max(0, v); return _vida; }
			vida = -5;
			c = vida;
			vida += 0.5;
			d = vida;
			var fija(default, never):Int = 7;
			e = fija;
		");
		check(s.execute(), 'for k => v y propiedades carga: ' + errors);
		check(s.get('a') == '21 auno1', 'for (k => v in ...): ' + s.get('a'));
		check(s.get('b') == 'h0la', 'import de un campo static e import in: ' + s.get('b'));
		check(s.get('c') == 0 && s.get('d') == 50 && s.get('e') == 7, 'propiedades del script: ${s.get('c')} ${s.get('d')}');
		clean();
		check(!make("var fija(default, never) = 1; fija = 2;").execute() && errors.length == 1, 'una propiedad (default, never) no se cambia: ' + errors);

		// interface, abstract, package, typedef, metadata, #if FLUXSCRIPT_X
		clean();
		s = make("
			package mods.prueba;
			typedef Datos = {nombre:String};
			interface Habla { function hablar():String; }
			@:keep abstract class Forma implements Habla {
				public function new() {}
				abstract public function area():Float;
				public function hablar() return 'area ' + area();
			}
			final class Cuadrado extends Forma {
				var lado:Float;
				public function new(l) { super(); lado = l; }
				override function area() return lado * lado;
			}
			a = new Cuadrado(3).hablar();
			#if FLUXSCRIPT_X b = true; #else b = false; #end
		");
		check(s.execute(), 'interface, abstract, package carga: ' + errors);
		check(s.get('a') == 'area 9' && s.get('b') == true, 'abstract class y #if FLUXSCRIPT_X: ' + s.get('a'));

		// errores claros
		clean();
		check(!make("class A extends NoExisteNada {} new A();").execute() && errors[0].indexOf('NoExisteNada') >= 0, 'extends de algo que no existe: ' + errors);
		clean();
		s = make("class A { public function new() {} } var a = new A(); function f() return a.noExiste();");
		check(s.execute() && s.call('f') == null && errors.length == 1 && errors[0].indexOf('noExiste') >= 0, 'método que no existe: ' + errors);
		clean();
		check(!make("class A extends A {} new A();").execute() && errors.length == 1, 'heredar de sí misma: ' + errors);

		// checkSyntax con FluxScript X
		check(FluxScript.checkSyntax("class A { var x(get, set):Int; }", 'a.fluxx') == null, 'checkSyntax de un .fluxx');
		check(FluxScript.checkSyntax("class A {}", 'a.flux') != null, 'checkSyntax de un .flux con clase da error');
	}
}
