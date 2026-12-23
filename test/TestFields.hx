import fluxscript.FluxFields;
import fluxscript.FluxScript;

/** Un personaje de otro engine: no tiene los nombres de Psych. */
@:keep
class Personaje
{
	public var id:String;
	public var alpha:Float = 1;

	public function new(id:String)
		this.id = id;
}

/** El estado del juego de otro engine. */
@:keep
class OtroJuego
{
	public var vida:Float = 1;
	public var jugador:Personaje = new Personaje('bf');
	public var puntos:Int = 0;

	public function new() {}
}

/** FluxFields: un engine traduce los nombres de Psych a los suyos. */
class TestFields
{
	public static function run(check:(Bool, String) -> Void, script:(String, ?Dynamic) -> FluxScript, errors:Array<String>):Void
	{
		var juego:OtroJuego = new OtroJuego();
		FluxFields.getter = function(obj:Dynamic, name:String):Dynamic {
			if (Std.isOfType(obj, OtroJuego))
				return switch (name)
				{
					case 'health': (obj : OtroJuego).vida;
					case 'boyfriend': (obj : OtroJuego).jugador;
					case 'gf': null; // existe, pero no hay
					default: FluxFields.UNHANDLED;
				}
			if (Std.isOfType(obj, Personaje) && name == 'curCharacter')
				return (obj : Personaje).id;
			return FluxFields.UNHANDLED;
		};
		FluxFields.setter = function(obj:Dynamic, name:String, value:Dynamic):Bool {
			if (Std.isOfType(obj, OtroJuego) && name == 'health')
			{
				(obj : OtroJuego).vida = value;
				return true;
			}
			return false;
		};
		FluxFields.parentFields = function(parent:Dynamic):Array<String> {
			return Std.isOfType(parent, OtroJuego) ? ['health', 'boyfriend', 'gf', 'puntos'] : null;
		};
		FluxFields.creator = function(cls:Dynamic, args:Array<Dynamic>):Dynamic {
			return (cls == Personaje && args.length == 3) ? new Personaje(args[2]) : null; // new Personaje(x, y, nombre)
		};

		errors.resize(0);
		var s:FluxScript = script("
			function leer() return boyfriend.curCharacter + ' ' + health;
			function cambiar() { health = 1.5; health += 0.25; health++; puntos += 3; boyfriend.alpha = 0.5; }
			function conJuego() { juego.health = 0.5; return juego.health; }
			function hayGf() return gf == null;
			function nuevo() return new Personaje(10, 20, 'pico').curCharacter + new Personaje('dad').id;
		", juego);
		s.set('juego', juego);
		s.set('Personaje', Personaje);
		check(s.execute(), 'FluxFields carga: ' + errors);
		check(s.call('leer') == 'bf 1', 'nombres de Psych en otro engine: ' + s.call('leer'));
		s.call('cambiar');
		check(juego.vida == 2.75 && juego.puntos == 3 && juego.jugador.alpha == 0.5, 'cambiar con los nombres de Psych: ${juego.vida} ${juego.puntos} ${juego.jugador.alpha}');
		check(s.call('conJuego') == 0.5 && juego.vida == 0.5, 'juego.health');
		check(s.call('hayGf') == true, 'un campo traducido que vale null');
		check(s.call('nuevo') == 'picodad', 'new con los argumentos de Psych: ' + s.call('nuevo'));
		check(errors.length == 0, 'FluxFields sin errores: ' + errors);

		FluxFields.getter = null;
		FluxFields.setter = null;
		FluxFields.parentFields = null;
		FluxFields.creator = null;

		// una función que llama Haxe solo (un tween, una señal...): el error se avisa y no sale
		var guardada:Dynamic = null;
		s = script("
			var veces = 0;
			guardar(function(x) { var local = x; veces++; if (x == 2) { var o = null; o.nada(); } return local * 10; });
			function cuantas() return veces;
			function dentro() { try { mal(); } catch (e:Dynamic) { return 'atrapado'; } return 'no'; }
			function mal() { var o = null; o.nada(); }
		");
		s.set('guardar', function(fn:Dynamic) guardada = fn);
		check(s.execute(), 'callback carga: ' + errors);
		check(guardada(1) == 10, 'callback que anda');
		check(guardada(2) == null && errors.length == 1 && errors[0].indexOf('callback') >= 0, 'callback que falla: ' + errors);
		check(guardada(3) == 30 && s.call('cuantas') == 3, 'el callback sigue andando');
		check(s.call('dentro') == 'atrapado' && errors.length == 1, 'try/catch del script igual que antes: ' + errors);
	}
}
