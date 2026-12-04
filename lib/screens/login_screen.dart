import 'package:flutter/material.dart';
import 'package:rive/rive.dart';
import 'dart:async';
//5.1 Importar Firebase Auth y la pantalla de productos
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'products_screen.dart';
import 'signup_screen.dart';
import 'forgot_password_dialog.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Controla si la contraseña se ve o se oculta
  bool _isObscure = true;

  // Controlador de la máquina de estados de Rive
  StateMachineController? _controller;
  // Variables (inputs) de la animación
  SMIBool? _isChecking;
  SMIBool? _isHandsUp;
  SMITrigger? _trigSuccess;
  SMITrigger? _trigFail;
  SMINumber? _numLook;

  //3.2 Timer para detener la animación de mirar a los lados después de 3 segundos
  Timer? _typingDebonce;

  //2.1 crear variable para FocusNode
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  //4.1 Controller email usuario 
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  //5.2 Variable para mostrar el CircularProgressIndicator mientras carga
  bool _isLoading = false;

  //5.2.1 Mensaje global único (OWASP): un SnackBar que nunca dice
  //cuál campo falló
  void _showLoginError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
  }

  //4.4
  //5.3 Convertir _onLogin en asíncrono (Future<void> ... async)
  Future<void> _onLogin() async {
    //Evitar doble toque mientras se autentica
    if (_isLoading) return;

    //recordar espacios en blanco accidentales
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;

    //A.1 OWASP: en el Login solo se revisa que los campos no estén vacíos.
    //No se valida el formato para no darle pistas a un atacante.
    final hasEmptyFields = email.isEmpty || pass.isEmpty;

    //4.5 Quitar el mensaje del intento anterior
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    //4.6 Cerrar el telcado y oso neutro
    FocusScope.of(context).unfocus();
    _typingDebonce?.cancel();
    _isChecking?.change(false);
    _isHandsUp?.change(false);
    _numLook?.value = 50.0;

    //4.7 Si falta algún campo, osito triste y detener aquí
    if (hasEmptyFields) {
      _showLoginError('Completa el correo y la contraseña');
      _trigFail?.fire();
      return;
    }

    //5.4 Activar el CircularProgressIndicator
    setState(() {
      _isLoading = true;
    });

    try {
      //5.5 Autenticar usuario en Firebase (esperamos un par de segundos para ver el loading)
      await Future.delayed(const Duration(seconds: 2));
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: pass,
      );

      //5.6 Apagar loading, disparar éxito del osito y esperar a que termine su animación
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      _trigSuccess?.fire();
      await Future.delayed(const Duration(seconds: 2));

      //5.7 Navegar a la pantalla de productos de Spring Boot
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const ProductsScreen()),
      );
    } on FirebaseAuthException catch (e) {
      //5.8 Si Firebase rechaza el login, apagar loading y mostrar al osito triste.
      //El mensaje es general: no se marca error en ningún campo específico
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      _showLoginError(
        e.code == 'network-request-failed'
            ? 'Sin conexión con Firebase. Revisa tu internet.'
            : 'Credenciales inválidas',
      );
      _trigFail?.fire();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      _showLoginError('No se pudo iniciar sesión. Intenta de nuevo.');
      _trigFail?.fire();
    }
  }


  //H2.13 Inicio de sesión con Google integrado al flujo del osito
  static bool _googleReady = false;

  Future<void> _onGoogleLogin() async {
    if (_isLoading) return;
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _isHandsUp?.change(false);
    _isChecking?.change(false);
    setState(() {
      _isLoading = true;
    });

    try {
      final google = GoogleSignIn.instance;
      //initialize() solo una vez; en Android toma el ID de cliente web
      //del recurso default_web_client_id
      if (!_googleReady) {
        await google.initialize();
        _googleReady = true;
      }
      //Abre el selector de cuentas de Google
      final account = await google.authenticate();
      //Con el idToken de Google se crea la credencial para Firebase
      final credential = GoogleAuthProvider.credential(
        idToken: account.authentication.idToken,
      );
      await FirebaseAuth.instance.signInWithCredential(credential);

      //Igual que el login normal: el osito celebra y navega al catálogo
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      _trigSuccess?.fire();
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const ProductsScreen()),
      );
    } on GoogleSignInException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      //Si el usuario cerró el selector no es un error
      if (e.code == GoogleSignInExceptionCode.canceled) return;
      debugPrint('Google Sign-In: ${e.code} ${e.description}');
      _showLoginError('No se pudo iniciar sesión con Google.');
      _trigFail?.fire();
    } catch (e) {
      if (!mounted) return;
      debugPrint('Google Sign-In: $e');
      setState(() {
        _isLoading = false;
      });
      _showLoginError('No se pudo iniciar sesión con Google.');
      _trigFail?.fire();
    }
  }

  //E.1 Inicio de sesión con GitHub (proveedor asignado) con el flujo del osito
  Future<void> _onGithubLogin() async {
    if (_isLoading) return;
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _isHandsUp?.change(false);
    _isChecking?.change(false);
    setState(() {
      _isLoading = true;
    });

    try {
      //E.2 Firebase abre la página de autorización de GitHub en el navegador
      //y regresa a la app con la sesión iniciada
      final provider = GithubAuthProvider()..addScope('read:user');
      await FirebaseAuth.instance.signInWithProvider(provider);

      //E.3 Igual que los otros logins: el osito celebra y navega al catálogo
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      _trigSuccess?.fire();
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const ProductsScreen()),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      debugPrint('GitHub Sign-In: ${e.code} ${e.message}');
      //E.4 Si el usuario cierra el navegador no es un error
      if (e.code == 'web-context-canceled' || e.code == 'canceled') return;
      _showLoginError(
        e.code == 'account-exists-with-different-credential'
            ? 'Ese correo ya entra con otro proveedor (Google o correo).'
            : 'No se pudo iniciar sesión con GitHub.',
      );
      _trigFail?.fire();
    } catch (e) {
      if (!mounted) return;
      debugPrint('GitHub Sign-In: $e');
      setState(() {
        _isLoading = false;
      });
      _showLoginError('No se pudo iniciar sesión con GitHub.');
      _trigFail?.fire();
    }
  }

  //2.2 Crear los oyentes (listeners)
  @override
  void initState() {
    super.initState();
    _emailFocusNode.addListener(() {
      if (_emailFocusNode.hasFocus) {
        if (_isHandsUp != null) {
          _isHandsUp?.change(false);
          _numLook?.value = 50.0;
        }
      }
    });

    _passwordFocusNode.addListener(() {
      //Manos arriba en password
      _isHandsUp?.change(_passwordFocusNode.hasFocus);
    });
  }

  @override
  Widget build(BuildContext context) {
    //Obtiene el tamaño de la pantalla
    final Size screenSize = MediaQuery.of(context).size;
    return Scaffold(
      body: SingleChildScrollView(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                SizedBox(
                  width: screenSize.width,
                  height: 200,
                  child: RiveAnimation.asset(
                    'assets/login_bear.riv',
                    stateMachines: const ['Login Machine'],
                    //1.2 Vincular la animación
                    onInit: (artboard) {
                      _controller = StateMachineController.fromArtboard(
                        artboard,
                        'Login Machine',
                      );
                      //1.3 Verificar que inició bien
                      if (_controller == null) return;
                      //Agregar el controlador al escenario
                      artboard.addController(_controller!);
                      //1.4 Vincular las variables
                      _isChecking = _controller!.findSMI('isChecking');
                      _isHandsUp = _controller!.findSMI('isHandsUp');
                      _trigSuccess = _controller!.findSMI('trigSuccess');
                      _trigFail = _controller!.findSMI('trigFail');
                      _numLook = _controller!.findSMI('numLook');
                    },
                  ),
                ),
                //Para separar elementos
                const SizedBox(height: 10),
                //Email
                TextField(
                  //4.8
                  controller: emailCtrl,
                  //2.3 Asignar el FocusNode al TextField
                  focusNode: _emailFocusNode,
                  //1.5 Vincular a campo de texto
                  onChanged: (value) {
                    if (_isHandsUp != null) {
                      //No tapes los ojos al ver el email
                      // _isHandsUp!.change(false);
                    }
                    //Si isChecking es null
                    if (_isChecking == null) return;
                    //Activa el modo chismoso
                    _isChecking!.change(true);
                    //3.4 Implementar recorrido de miradas a los lados mientras se escribe
                    //Ajuste de limites del 0 a 100
                    //80 medida de calibración
                    final lookValue =
                        (value.length / 80.0 * 100.0).clamp(0.0, 100.0);
                    _numLook?.value = lookValue;

                    //3.5 Debounce: si vuelve a teclear, reinicia el contador
                    _typingDebonce?.cancel();
                    //Crear nuevo timer
                    _typingDebonce = Timer(const Duration(seconds: 3), () {
                      //Si se cierra la pantalla, termina la ejecución
                      if (!mounted) return;
                      //Mirada neutra
                      _isChecking?.change(false);
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'E-mail',
                    prefixIcon: const Icon(Icons.email),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                //Contraseña
                TextField(
                  controller: passCtrl,
                  //2.3 Asignar el FocusNode al TextField
                  focusNode: _passwordFocusNode,
                  //1.5 Vincular a campo de texto
                  onChanged: (value) {
                    if (_isChecking != null) {
                      //No actives el modo chismoso en contraseña
                      //_isChecking!.change(false);
                    }
                    //Si isHandsUp es null
                    if (_isHandsUp == null) return;
                    //Tapa los ojos
                    _isHandsUp!.change(true);
                  },
                  obscureText: _isObscure,
                  decoration: InputDecoration(
                    hintText: 'Contraseña',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          _isObscure = !_isObscure;
                        });
                      },
                      icon: Icon(
                        _isObscure ? Icons.visibility : Icons.visibility_off,
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                //C.0 "Forgot password?" abre el diálogo de recuperación
                //y le pasa el correo si ya estaba escrito
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      //Quitar el foco del campo activo antes de abrir el
                      //diálogo; así, al cerrarlo, Flutter no lo vuelve a
                      //enfocar y el teclado no se abre solo
                      FocusManager.instance.primaryFocus?.unfocus();
                      showDialog(
                        context: context,
                        builder: (_) => ForgotPasswordDialog(
                          initialEmail: emailCtrl.text.trim(),
                        ),
                      );
                    },
                    child: const Text(
                      "Forgot password?",
                      style: TextStyle(
                        color: Colors.black87,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                MaterialButton(
                  onPressed: _onLogin,
                  minWidth: screenSize.width,
                  height: 50,
                  color: Colors.blue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  //5.9 Mostrar CircularProgressIndicator si está cargando, o el texto Login
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Login',
                          style: TextStyle(color: Colors.white, fontSize: 18),
                        ),
                ),
                const SizedBox(height: 12),
                //H2.14 Botón "Continuar con Google"
                OutlinedButton.icon(
                  onPressed: _onGoogleLogin,
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size(screenSize.width, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Text(
                    'G',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF4285F4),
                    ),
                  ),
                  label: const Text(
                    'Continuar con Google',
                    style: TextStyle(fontSize: 16, color: Colors.black87),
                  ),
                ),
                const SizedBox(height: 12),
                //E.5 Botón "Continuar con GitHub"
                MaterialButton(
                  onPressed: _onGithubLogin,
                  minWidth: screenSize.width,
                  height: 50,
                  color: const Color(0xFF24292F),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.code, color: Colors.white),
                      SizedBox(width: 10),
                      Text(
                        'Continuar con GitHub',
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: screenSize.width,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text("Don't have an account?"),
                      TextButton(
                        //B.0 Abrir el Registro con push (para poder regresar).
                        //Si se creó la cuenta, regresa el correo y lo escribimos
                        onPressed: () async {
                          final newEmail = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SignUpScreen(),
                            ),
                          );
                          if (newEmail != null) {
                            emailCtrl.text = newEmail;
                            passCtrl.clear();
                          }
                        },
                        child: const Text(
                          "Sign up",
                          style: TextStyle(
                            color: Colors.blue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    // Liberar los FocusNodes
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    // Liberar los controladores de texto
    emailCtrl.dispose();
    passCtrl.dispose();
    // Cancelar el timer si sigue activo
    _typingDebonce?.cancel();
    super.dispose();
  }
}
