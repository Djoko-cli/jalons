"""Tests de outils/publication.py (plan 4, tâche 8).

Lancer, dans l'environnement neutre :
  env -i PATH=/usr/bin:/bin HOME="$HOME" python3 -m unittest discover -s outils/tests -p 'test_publication.py'

Aucune commande réelle : les outils (codesign, security, openssl, ditto, xcrun, spctl, l'assembleur) sont
remplacés par FauxOutils, qui note ses appels et fabrique à la main les fichiers que les vrais produiraient.
Toutes les identités sont inventées. Les valeurs « interdites » plantées (chemin personnel, courriel) sont assemblées
à l'exécution, à partir de morceaux, sinon la garde pre-push refuserait ce fichier lui-même.
"""
import contextlib
import datetime
import hashlib
import io
import json
import os
import plistlib
import re
import shutil
import sys
import tempfile
import unittest
import zipfile
from types import SimpleNamespace
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import publication  # noqa: E402

RACINE = '/private/tmp/jalons-publication/essais'

# --- Valeurs plantées (inventées, assemblées à l'exécution) ----------------------------------------------------
TITULAIRE = 'Prénom Nom'
EQUIPE = 'ABCDE12345'
CERTIFICAT_ESSAI = b'certificat-essai'
EMPREINTE = hashlib.sha1(CERTIFICAT_ESSAI).hexdigest().upper()  # le SHA-1 du certificat du profil inventé
IDENTIFIANT_APP = 'io.github.djoko-cli.jalons'
CONTENEUR = 'iCloud.io.github.djoko-cli.jalons'
MAINTENANT = datetime.datetime(2026, 12, 4, 12, 0, 0)       # l'instant que rendent les faux outils
FIN_PROFIL = datetime.datetime(2044, 6, 1, 0, 0, 0)
FIN_CERTIFICAT = datetime.datetime(2031, 9, 17, 12, 0, 0)
MOIS = ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec')
# Le profil inventé porte le titulaire et l'équipe, comme un vrai : la garde doit le retirer avant de chercher.
CONTENU_PROFIL = ('profil inventé de %s (%s)' % (TITULAIRE, EQUIPE)).encode()
COURRIEL = 'essai' + '@' + 'exemple' + '.invalide'
CHEMIN_PERSO = '/Us' + 'ers/Essai/Dev/jalons'
NOM_COMPLET = 'Developer ID Application: %s (%s)' % (TITULAIRE, EQUIPE)
SUJET = 'UID=%s,CN=%s,OU=%s,O=%s,C=FR' % (EQUIPE, NOM_COMPLET, EQUIPE, TITULAIRE)
EMETTEUR = 'CN=Developer ID Certification Authority,OU=G2,O=Apple Inc.,C=US'
NOTARISATION_ACCEPTEE = json.dumps({'id': 'essai', 'status': 'Accepted', 'message': 'Processing complete'})
PLANTE = ('%s ; %s.io.github.djoko-cli.jalons ; %s ; %s ; Apple Development: Autre Nom (ZZZZZ99999)'
          % (NOM_COMPLET, EQUIPE, EMPREINTE.lower(), COURRIEL))


def profil_essai(retirer=(), droits_plus=None, droits_retirer=(), **haut):
    """Le contenu (plist) d'un profil Developer ID inventé, tel que le rend security cms -D. retirer : clés du haut à
    ôter ; droits_plus, droits_retirer : ce qui s'ajoute ou s'ôte dans Entitlements ; haut : clés du haut à remplacer."""
    profil = {
        'Name': 'Profil inventé', 'ProvisionsAllDevices': True, 'Platform': ['OSX'],
        'DeveloperCertificates': [CERTIFICAT_ESSAI], 'ExpirationDate': FIN_PROFIL, 'TeamIdentifier': [EQUIPE],
        'Entitlements': {
            'com.apple.application-identifier': '%s.%s' % (EQUIPE, IDENTIFIANT_APP),
            'com.apple.developer.team-identifier': EQUIPE,
            'com.apple.developer.icloud-container-identifiers': [CONTENEUR],
            'com.apple.developer.icloud-services': '*',
            'com.apple.developer.icloud-container-environment': 'Production',
            'keychain-access-groups': ['%s.*' % EQUIPE],
        }}
    profil.update(haut)
    profil['Entitlements'].update(droits_plus or {})
    for cle in droits_retirer:
        profil['Entitlements'].pop(cle, None)
    for cle in retirer:
        profil.pop(cle, None)
    return profil


def droits_attendus():
    """Les cinq droits que la publication signe, écrits en clair ici (jamais calculés par le code testé)."""
    return {'com.apple.application-identifier': '%s.%s' % (EQUIPE, IDENTIFIANT_APP),
            'com.apple.developer.team-identifier': EQUIPE,
            'com.apple.developer.icloud-container-identifiers': [CONTENEUR],
            'com.apple.developer.icloud-services': ['CloudKit'],
            'com.apple.developer.icloud-container-environment': 'Production'}


def vu(texte):
    """Ce qui, dans le texte, survit des formes interdites (liste de noms, jamais de valeurs de la maison)."""
    formes = {'titulaire': TITULAIRE, 'équipe': EQUIPE, 'empreinte': EMPREINTE.lower(), 'courriel': COURRIEL,
              'autre libellé': 'Autre Nom', 'empreinte majuscules': EMPREINTE}
    return sorted(nom for nom, valeur in formes.items() if valeur in texte)


def sans_bruit():
    return contextlib.redirect_stdout(io.StringIO())


class FauxOutils(publication.Outils):
    """Les outils externes, sans aucune commande réelle. Les appels sont notés dans self.appels."""

    def __init__(self, env=None, identites=None, emetteur=EMETTEUR, retrait_rate=False, ressources=None,
                 signature=b'signature', notarisation=NOTARISATION_ACCEPTEE, echec_signature=None,
                 droits=None, echecs=None, entrees_zip=None, version_code='0.6.0', arbre='', profil=None,
                 fin_certificat=FIN_CERTIFICAT, maintenant=MAINTENANT, alterer_profil=False, fins_certificats=None,
                 apres_cms=None):
        super().__init__(env)
        self.appels = []
        self.profil = profil_essai() if profil is None else profil   # ce que rend security cms -D -i
        self.fin_certificat = fin_certificat    # ce que rend openssl x509 -enddate
        self.instant = maintenant               # l'instant que rend maintenant()
        self.fins_certificats = fins_certificats or {}   # contenu DER d'un certificat -> sa fin (sinon fin_certificat)
        self.apres_cms = apres_cms              # appelé après chaque lecture du profil par security cms (le fichier change)
        self.contenus_cms = []                  # le contenu du fichier que security cms a lu, à chaque appel
        self.alterer_profil = alterer_profil    # signer le paquet altère le profil embarqué (une panne simulée)
        self.droits_signes = {}                 # les droits que la dernière signature a reçus (fichier --entitlements)
        self.droits_vus = []                    # le contenu du fichier de droits, à chaque signature
        self.profil_au_strip = []               # le profil était-il déjà embarqué quand strip a passé ?
        self.signatures = []                    # (code, profil embarqué ?, fichier de droits présent ?) par signature
        self.version_code = version_code    # ce que « lit » la version du code (scripts/build-app.sh)
        self.arbre = arbre                  # ce que rendrait git status --porcelain (vide : arbre propre)
        self.identites = [(EMPREINTE, NOM_COMPLET)] if identites is None else identites
        self.emetteur = emetteur
        self.retrait_rate = retrait_rate
        self.ressources = ressources or {}
        self.signature = signature
        self.notarisation = notarisation
        self.echec_signature = echec_signature
        self.droits = droits                # None : les droits lus sont ceux de la dernière signature
        self.echecs = echecs or {}          # nom d'outil -> (code, sortie, erreur) : l'outil échoue toujours
        self.entrees_zip = entrees_zip or {}  # entrées plantées dans chaque archive créée (nom -> contenu)

    def executer(self, cmd, entree=None):
        self.appels.append(list(cmd))
        nom = os.path.basename(cmd[0])
        for cle, echec in self.echecs.items():
            # la clé est un nom d'outil, ou (nom d'outil, argument) pour ne faire échouer qu'un de ses appels
            if cle == nom or (isinstance(cle, tuple) and cle[0] == nom and cle[1] in cmd):
                return self.rendre(*echec)
        if nom == 'bash':
            return self._assembler(cmd)
        if nom == 'strip':
            self.profil_au_strip.append(self._profil_present(cmd[-1]))
        if nom == 'security':
            return self._security(cmd)
        if nom == 'openssl':
            return self._openssl(cmd)
        if nom == 'codesign':
            return self._codesign(cmd)
        if nom == 'ditto':
            return self._ditto(cmd)
        if nom == 'xcrun' and cmd[1] == 'notarytool' and cmd[2] == 'submit':
            return self.rendre(0, self.notarisation)
        return self.rendre(0)

    def version_du_code(self, depot):
        return self.version_code

    def maintenant(self):
        return self.instant

    def etat_de_l_arbre(self, depot):
        return self.arbre

    @staticmethod
    def rendre(code, sortie='', erreur=''):
        return SimpleNamespace(code=code, sortie=sortie, erreur=erreur)

    def _assembler(self, cmd):
        sortie = cmd[cmd.index('--sortie') + 1]
        identifiant = cmd[cmd.index('--identifiant') + 1] if '--identifiant' in cmd else 'io.github.djoko-cli.jalons'
        suffixe = identifiant[len('io.github.djoko-cli.jalons.'):] if identifiant != 'io.github.djoko-cli.jalons' else ''
        app = os.path.join(sortie, 'Jalons%s.app' % ('-' + suffixe if suffixe else ''))
        os.makedirs(os.path.join(app, 'Contents', 'MacOS'))
        os.makedirs(os.path.join(app, 'Contents', 'Resources'))
        with open(os.path.join(app, 'Contents', 'MacOS', 'Jalons'), 'wb') as f:
            f.write(b'binaire')
        with open(os.path.join(app, 'Contents', 'Info.plist'), 'wb') as f:
            plistlib.dump({'CFBundleIdentifier': identifiant}, f)
        for rel, contenu in self.ressources.items():
            chemin = os.path.join(app, rel)
            os.makedirs(os.path.dirname(chemin), exist_ok=True)
            with open(chemin, 'wb') as f:
                f.write(contenu)
        return self.rendre(0, 'assemblage\n%s\n' % app)

    @staticmethod
    def _profil_present(chemin):
        """Le profil est-il embarqué dans l'app dont ce chemin (le paquet ou l'un de ses codes) fait partie ?"""
        app = chemin[:chemin.index('.app') + 4] if '.app' in chemin else chemin
        return os.path.isfile(os.path.join(app, 'Contents', 'embedded.provisionprofile'))

    def _security(self, cmd):
        if cmd[1] == 'cms':
            with open(cmd[-1], 'rb') as f:
                self.contenus_cms.append(f.read())
            sortie = plistlib.dumps(self.profil).decode()
            if self.apres_cms:
                self.apres_cms()
            return self.rendre(0, sortie)
        if cmd[1] == 'find-identity':
            lignes = ['  %d) %s "%s"' % (i, e, n) for i, (e, n) in enumerate(self.identites, 1)]
            return self.rendre(0, '\n'.join(lignes + ['     %d valid identities found' % len(self.identites)]) + '\n')
        blocs = ['SHA-1 hash: %s\n-----BEGIN CERTIFICATE-----\nAAAA\n-----END CERTIFICATE-----' % e
                 for e, _ in self.identites]
        return self.rendre(0, '\n'.join(blocs) + '\n')

    def _openssl(self, cmd):
        if '-enddate' in cmd:
            with open(cmd[cmd.index('-in') + 1], 'rb') as fichier:
                f = self.fins_certificats.get(fichier.read(), self.fin_certificat)
            return self.rendre(0, 'notAfter=%s %02d %02d:%02d:%02d %d GMT\n'
                               % (MOIS[f.month - 1], f.day, f.hour, f.minute, f.second, f.year))
        if '-text' in cmd:
            return self.rendre(0, 'Certificate:\n    Data:\n        Version: 3 (0x2)\n')
        fp = ':'.join(EMPREINTE[i:i + 2] for i in range(0, 40, 2))
        return self.rendre(0, 'subject=%s\nissuer=%s\nsha1 Fingerprint=%s\n' % (SUJET, self.emetteur, fp))

    def _codesign(self, cmd):
        if '--force' in cmd:
            if self.echec_signature:
                return self.rendre(1, '', self.echec_signature)
            fichier = cmd[cmd.index('--entitlements') + 1] if '--entitlements' in cmd else None
            if fichier and not os.path.isfile(fichier):
                return self.rendre(1, '', 'fichier de droits illisible')
            self.droits_signes = {}
            if fichier:
                with open(fichier, 'rb') as f:
                    self.droits_signes = plistlib.load(f)
            self.droits_vus.append(self.droits_signes)
            self.signatures.append((cmd[-1], self._profil_present(cmd[-1]), bool(fichier)))
            if self.alterer_profil and cmd[-1].endswith('.app') and self._profil_present(cmd[-1]):
                with open(os.path.join(cmd[-1], 'Contents', 'embedded.provisionprofile'), 'ab') as f:
                    f.write(b'!')
            if cmd[-1].endswith('.app'):
                dossier = os.path.join(cmd[-1], 'Contents', '_CodeSignature')
                os.makedirs(dossier, exist_ok=True)
                with open(os.path.join(dossier, 'CodeResources'), 'wb') as f:
                    f.write(self.signature)
            return self.rendre(0)
        if '--remove-signature' in cmd:
            if self.retrait_rate:
                return self.rendre(1, '', 'code object is not signed at all')
            if cmd[-1].endswith('.app'):
                shutil.rmtree(os.path.join(cmd[-1], 'Contents', '_CodeSignature'), ignore_errors=True)
            return self.rendre(0)
        if '--entitlements' in cmd:
            if self.droits is not None:
                return self.rendre(0, self.droits)
            return self.rendre(0, plistlib.dumps(self.droits_signes).decode() if self.droits_signes else '')
        if any(x.startswith('--extract-certificates=') for x in cmd):
            prefixe = [x for x in cmd if x.startswith('--extract-certificates=')][0].split('=', 1)[1]
            with open(prefixe + '0', 'wb') as f:
                f.write(b'der')
            return self.rendre(0)
        if '-r-' in cmd:
            return self.rendre(0, 'designated => anchor apple generic and certificate leaf[subject.OU] = %s\n' % EQUIPE)
        return self.rendre(0)

    def _ditto(self, cmd):
        if '-c' in cmd:
            source, archive = cmd[-2], cmd[-1]
            parent = os.path.dirname(source)
            with zipfile.ZipFile(archive, 'w') as z:
                for racine, _, fichiers in os.walk(source):
                    for n in fichiers:
                        p = os.path.join(racine, n)
                        z.write(p, os.path.relpath(p, parent))
                for entree, contenu in self.entrees_zip.items():
                    z.writestr(entree, contenu)
        else:
            with zipfile.ZipFile(cmd[-2]) as z:
                z.extractall(cmd[-1])
        return self.rendre(0)

    def etapes(self):
        """Les gestes de la publication, dans l'ordre des appels, chacun sous son nom."""
        liste = []
        for c in self.appels:
            nom = os.path.basename(c[0])
            geste = None
            if nom == 'bash' and c[1].endswith('build-app.sh'):
                geste = 'assembler'
            elif nom == 'codesign' and '--force' in c:
                geste = 'signer'
            elif nom == 'codesign' and '--verify' in c:
                geste = 'vérifier'
            elif nom == 'codesign' and '--remove-signature' in c:
                geste = 'garder'
            elif nom == 'ditto' and '-c' in c:
                geste = 'archiver'
            elif nom == 'ditto' and '-x' in c:
                geste = 'garder'
            elif nom == 'xcrun' and c[1] == 'notarytool' and c[2] == 'submit':
                geste = 'notariser'
            elif nom == 'xcrun' and c[1] == 'stapler' and c[2] == 'staple':
                geste = 'agrafer'
            elif nom == 'spctl':
                geste = 'évaluer'
            elif nom == 'xcrun' and c[1] == 'stapler' and c[2] == 'validate':
                geste = 'valider'
            if geste and (not liste or liste[-1] != geste):
                liste.append(geste)
        return liste


class Base(unittest.TestCase):
    def setUp(self):
        os.makedirs(RACINE, exist_ok=True)
        self.tmp = tempfile.mkdtemp(dir=RACINE)
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.depot = os.path.join(self.tmp, 'depot')
        os.makedirs(self.depot)
        self.cache = os.path.join(self.tmp, 'cache')  # la racine du travail (hors du dépôt)
        self.liste = os.path.join(self.depot, 'garde.local.txt')
        self.ecrire_liste(TITULAIRE, EQUIPE)
        self.addCleanup(publication.definir_valeurs_masquees, [])
        self.profil = os.path.join(self.tmp, 'profil.provisionprofile')   # le profil inventé (jamais un vrai)
        with open(self.profil, 'wb') as f:
            f.write(CONTENU_PROFIL)

    def ecrire_liste(self, *valeurs):
        with open(self.liste, 'w', encoding='utf-8') as f:
            f.write('# valeurs d\'essai\n%s\n' % '\n'.join(valeurs))

    def env(self, **plus):
        """L'environnement neutre, recalculé à chaque appel."""
        e = {'PATH': '/usr/bin:/bin', 'HOME': '/home/exemple', 'NOTARISER': '1',
             'PROFIL_NOTARISATION': 'djoko-notarisation', 'PROFIL_APPROVISIONNEMENT': self.profil}
        e.update(plus)
        return e

    def args(self, repetition=False):
        return SimpleNamespace(version='0.6.0', repetition=repetition, depot=self.depot, racine_travail=self.cache)

    def publier(self, o=None, repetition=False, **env):
        e = self.env(**env)
        o = o or FauxOutils(e)
        with sans_bruit():
            sortie = publication.publier(self.args(repetition), o, e)
        return o, sortie


class TestMasque(Base):
    def test_masque_titulaire_equipe_empreinte_et_courriel(self):
        masque = publication.masquer_identite(PLANTE)
        self.assertEqual([], vu(masque), masque)
        self.assertNotIn('ZZZZZ99999', masque)
        # Les échappements « \= » qu'écrit xcodebuild sont retirés avant le masque.
        masque = publication.masquer_identite(PLANTE.replace('=', '\\=') + ' X\\=Y')
        self.assertEqual([], vu(masque), masque)
        self.assertIn('X=Y', masque)

    def test_masque_chaque_libelle_de_la_session_seul(self):
        # Les dix libellés de ~/.claude/outils/masquer, chacun testé seul, avec ou sans équipe entre parenthèses.
        libelles = ('Apple Development', 'Apple Distribution', 'Developer ID Application', 'Developer ID Installer',
                    'iPhone Developer', 'iPhone Distribution', 'Mac Developer', 'Mac Installer Distribution',
                    '3rd Party Mac Developer Application', '3rd Party Mac Developer Installer')
        for libelle in libelles:
            for echantillon in ('%s: %s (%s)', '%s: %s', '"%s: %s"'):
                with self.subTest(libelle=libelle, forme=echantillon):
                    texte = echantillon % ((libelle, TITULAIRE, EQUIPE) if echantillon.count('%s') == 3
                                           else (libelle, TITULAIRE))
                    masque = publication.masquer_identite(texte)
                    self.assertEqual([], vu(masque), masque)
                    self.assertIn('<titulaire>', masque)

    def test_masque_les_deux_points_avec_ou_sans_espaces(self):
        for libelle in ('Developer ID Application', 'Mac Developer', '3rd Party Mac Developer Installer'):
            for separateur in (':', ' :', ': ', ' : ', ':  ', '\t:\t'):
                for fin in (' (%s)' % EQUIPE, '(%s)' % EQUIPE, ''):
                    with self.subTest(libelle=libelle, separateur=separateur, fin=fin):
                        masque = publication.masquer_identite('%s%s%s%s' % (libelle, separateur, TITULAIRE, fin))
                        self.assertEqual([], vu(masque), masque)

    def test_masque_un_titulaire_invente_que_la_relecture_laissait_en_clair(self):
        for ligne in ('Mac Developer: %s (%s)' % (TITULAIRE, EQUIPE),
                      'iPhone Distribution:%s (%s)' % (TITULAIRE, EQUIPE),
                      '3rd Party Mac Developer Application : %s' % TITULAIRE):
            with self.subTest(ligne=ligne):
                self.assertEqual([], vu(publication.masquer_identite(ligne)))

    def test_masque_le_titulaire_d_un_O_a_virgule_echappee(self):
        for sujet in ('O=Prénom\\, Nom', 'CN=x,O=Prénom\\, Nom,C=FR', 'O = Prénom\\, Nom\\, Fils,C=FR'):
            with self.subTest(sujet=sujet):
                masque = publication.masquer_identite(sujet)
                self.assertNotIn('Prénom', masque)
                self.assertNotIn('Nom', masque)
                self.assertNotIn('Fils', masque)
        self.assertEqual('CN=x,O=<titulaire>,C=FR',
                         publication.masquer_identite('CN=x,O=Prénom\\, Nom,C=FR'))

    def test_masque_le_texte_d_une_exception(self):
        # Une commande qui échoue : son erreur, sa sortie et sa ligne de commande passent par le masque.
        o = FauxOutils(self.env(), echec_signature=PLANTE)
        sortie, erreur = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(sortie), contextlib.redirect_stderr(erreur):
            code = publication.main(['0.6.0'], o, self.env(), self.depot, self.cache)
        self.assertEqual(1, code)
        self.assertEqual([], vu(erreur.getvalue() + sortie.getvalue()), erreur.getvalue())
        self.assertIn('<equipe>', erreur.getvalue())
        # Un refus qui nommerait une identité : même masque.
        erreur = io.StringIO()
        with mock.patch.object(publication, 'publier', side_effect=publication.Refus(PLANTE)), \
                contextlib.redirect_stderr(erreur):
            self.assertEqual(1, publication.main(['0.6.0'], None, self.env(), self.depot, self.cache))
        self.assertEqual([], vu(erreur.getvalue()), erreur.getvalue())
        # Une erreur du système (OSError) : même masque.
        erreur = io.StringIO()
        with mock.patch.object(publication, 'publier', side_effect=OSError(PLANTE)), \
                contextlib.redirect_stderr(erreur):
            self.assertEqual(1, publication.main(['0.6.0'], None, self.env(), self.depot, self.cache))
        self.assertEqual([], vu(erreur.getvalue()), erreur.getvalue())

    def test_dire_masque(self):
        sortie = io.StringIO()
        with contextlib.redirect_stdout(sortie):
            publication.dire(PLANTE)
        self.assertEqual([], vu(sortie.getvalue()), sortie.getvalue())

    def test_tout_ce_que_le_deroulement_affiche_est_masque(self):
        # Le dessin planté par les faux outils (exigence avec l'équipe) ne survit pas dans la sortie normale.
        e = self.env()
        sortie = io.StringIO()
        with contextlib.redirect_stdout(sortie):
            publication.publier(self.args(), FauxOutils(e), e)
        self.assertEqual([], vu(sortie.getvalue()), sortie.getvalue())
        self.assertIn('<equipe>', sortie.getvalue())


class TestIdentite(Base):
    def lancer_refuse(self, o):
        e = self.env()
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertEqual([], vu(str(r.exception)))
        self.assertNotIn('assembler', o.etapes())  # refusé avant toute construction
        self.assertNotIn('signer', o.etapes())

    def test_identite_aucune_refus(self):
        self.lancer_refuse(FauxOutils(self.env(), identites=[]))

    def test_identite_deux_refus(self):
        autre = '89ABCDEF0123456789ABCDEF0123456789ABCDEF'
        self.lancer_refuse(FauxOutils(self.env(), identites=[(EMPREINTE, NOM_COMPLET),
                                                             (autre, 'Developer ID Application: Autre Nom (ZZZZZ99999)')]))

    def test_identite_emetteur_inconnu_refus(self):
        self.lancer_refuse(FauxOutils(self.env(), emetteur='CN=Autorite Quelconque,O=Quelqu un,C=FR'))

    def test_notarisation_exige_le_developer_id(self):
        # NOTARISER=1 avec une signature ad hoc : refus, avant toute construction, répétition comprise.
        for repetition in (True, False):
            e = self.env(IDENTITE_SIGNATURE='-')
            o = FauxOutils(e)
            with sans_bruit(), self.assertRaises(publication.Refus):
                publication.publier(self.args(repetition), o, e)
            self.assertEqual([], o.appels)

    def test_cliquet_hors_repetition(self):
        for plus in ({'IDENTITE_SIGNATURE': '-', 'NOTARISER': '0'}, {'NOTARISER': '0'},
                     {'IDENTITE_SIGNATURE': 'Autre identite'}):
            e = self.env(**plus)
            o = FauxOutils(e)
            with sans_bruit(), self.assertRaises(publication.Refus):
                publication.publier(self.args(False), o, e)
            self.assertEqual([], o.appels, plus)

    def test_version_invalide_refus(self):
        e = self.env()
        a = self.args()
        a.version = '0.6.0-dev'
        with sans_bruit(), self.assertRaises(publication.Refus):
            publication.publier(a, FauxOutils(e), e)

    def test_profil_de_notarisation_absent_refus(self):
        e = self.env(PROFIL_NOTARISATION='')
        with sans_bruit(), self.assertRaises(publication.Refus):
            publication.publier(self.args(), FauxOutils(e), e)

    def test_liste_locale_absente_refus(self):
        os.remove(self.liste)
        e = self.env()
        o = FauxOutils(e)
        with sans_bruit(), self.assertRaises(publication.Refus):
            publication.publier(self.args(), o, e)
        self.assertEqual([], o.appels)


class TestGarde(Base):
    def test_garde_cheminPersonnel_dansUneRessource_refus(self):
        o = FauxOutils(self.env(), ressources={'Contents/Resources/reglages.json':
                                               ('{"dossier": "%s"}' % CHEMIN_PERSO).encode()})
        e = self.env()
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('reglages.json', str(r.exception))
        self.assertNotIn('Essai', str(r.exception))  # le chemin planté n'est pas recopié
        # Rien n'est livré : ni archive, ni somme.
        sortie = os.path.join(self.depot, 'build', 'publication', '0.6.0')
        self.assertFalse(os.path.exists(os.path.join(sortie, 'Jalons-0.6.0.zip')))
        self.assertFalse(os.path.exists(os.path.join(sortie, 'SHA256SUMS')))

    def test_garde_valeurDeLaListeLocale_dansUneRessource_refus(self):
        o = FauxOutils(self.env(), ressources={'Contents/Resources/notes.txt': ('par %s' % TITULAIRE).encode()})
        e = self.env()
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('notes.txt', str(r.exception))
        self.assertEqual([], vu(str(r.exception)))
        self.assertIn('ligne 2', str(r.exception))

    def test_garde_titulaireDansLaSignatureSeulement_accepte(self):
        # Le faux nom légal vit dans la signature (retirée de la copie) et nulle part ailleurs : accepté.
        signature = ('%s (%s)' % (TITULAIRE, EQUIPE)).encode()
        o, sortie = self.publier(FauxOutils(self.env(), signature=signature))
        self.assertTrue(os.path.isfile(os.path.join(sortie, 'Jalons-0.6.0.zip')))
        # La preuve que le nom est bien dans l'archive finale, et qu'il ne passe que parce qu'on le retire :
        with zipfile.ZipFile(os.path.join(sortie, 'Jalons-0.6.0.zip')) as z:
            contenus = b''.join(z.read(n) for n in z.namelist())
        self.assertIn(signature, contenus)

    def test_garde_retraitDeSignatureRate_refus(self):
        o = FauxOutils(self.env(), retrait_rate=True)
        e = self.env()
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('ne se retire pas', str(r.exception))
        sortie = os.path.join(self.depot, 'build', 'publication', '0.6.0')
        self.assertFalse(os.path.exists(os.path.join(sortie, 'Jalons-0.6.0.zip')))
        self.assertFalse(os.path.exists(os.path.join(sortie, 'SHA256SUMS')))

    def test_garde_lit_les_motifs_sans_casse_et_sans_les_afficher(self):
        motifs = publication.motifs_liste_locale(self.liste)
        self.assertEqual(2, len(motifs))
        self.assertEqual([], vu(' '.join(m[1] for m in motifs)))
        dossier = os.path.join(self.tmp, 'copie')
        os.makedirs(dossier)
        with open(os.path.join(dossier, 'x.txt'), 'wb') as f:
            f.write(TITULAIRE.encode().upper() + b' ' + EQUIPE.lower().encode())
        self.assertEqual(['x.txt'], [t[0] for t in publication.chemins_personnels(dossier, motifs)])

    def test_garde_nom_de_fichier_personnel_tu(self):
        dossier = os.path.join(self.tmp, 'copie')
        os.makedirs(dossier)
        open(os.path.join(dossier, EQUIPE + '.txt'), 'w').close()
        trouves = publication.chemins_personnels(dossier, publication.motifs_liste_locale(self.liste))
        self.assertEqual([('(un nom de fichier)', 'une valeur de la liste locale (ligne 3)')], trouves)


class TestDeroulement(Base):
    def test_ordre_des_gestes(self):
        o, _ = self.publier()
        # La garde passe d'abord sur l'archive de soumission, avant l'envoi à Apple, puis sur l'archive finale.
        self.assertEqual(['assembler', 'signer', 'vérifier', 'archiver', 'garder', 'notariser', 'agrafer', 'archiver',
                          'évaluer', 'valider', 'garder'], o.etapes())

    def test_signature_binaire_puis_paquet_sans_deep_ni_droits(self):
        o, sortie = self.publier()
        signatures = [c for c in o.appels if os.path.basename(c[0]) == 'codesign' and '--force' in c]
        self.assertEqual(2, len(signatures))
        self.assertTrue(signatures[0][-1].endswith('Contents/MacOS/Jalons'))
        self.assertTrue(signatures[1][-1].endswith('.app'))
        for c in signatures:
            self.assertEqual(['--sign', EMPREINTE], c[c.index('--sign'):c.index('--sign') + 2])
            self.assertEqual('runtime', c[c.index('--options') + 1])
            self.assertIn('--timestamp', c)
            # Developer ID : les droits tirés du profil, par un fichier qui précède le chemin du code signé.
            self.assertEqual(['--entitlements'], c[-3:-2])
        self.assertEqual(signatures[0][-2], signatures[1][-2])
        for c in o.appels:
            self.assertNotIn('--deep', c)

    def test_verification_par_exigence_ecrite_dans_le_travail(self):
        o, sortie = self.publier()
        verif = [c for c in o.appels if '--verify' in c]
        self.assertEqual(1, len(verif))
        self.assertIn('--strict', verif[0])
        self.assertTrue(any(x.startswith('-R=anchor apple generic') for x in verif[0]))
        # Le travail est hors des produits et hors du dépôt : l'exigence (l'équipe) n'est pas dans build/.
        exigence = os.path.join(self.cache, 'publication', '0.6.0', 'exigence.txt')
        self.assertTrue(os.path.isfile(exigence))
        self.assertFalse(os.path.exists(os.path.join(sortie, 'exigence.txt')))

    def test_notarisation_par_le_profil_et_archive_avant_agrafe(self):
        o, _ = self.publier()
        soumission = [c for c in o.appels if c[1:3] == ['notarytool', 'submit']][0]
        self.assertEqual(['--keychain-profile', 'djoko-notarisation', '--wait', '--output-format', 'json'],
                         soumission[-5:])
        self.assertTrue(soumission[3].endswith('.zip'))
        ditto = [c for c in o.appels if os.path.basename(c[0]) == 'ditto' and '-c' in c]
        self.assertEqual(2, len(ditto))
        for c in ditto:
            # C2 : ni ressources ni attributs étendus (entrées AppleDouble « ._* ») dans l'archive.
            self.assertEqual(['-c', '-k', '--norsrc', '--noextattr', '--keepParent'], c[1:6])
        evaluer = [c for c in o.appels if os.path.basename(c[0]) == 'spctl'][0]
        self.assertEqual(['-a', '-vv', '-t', 'exec'], evaluer[1:5])

    def test_notarisation_refusee_par_apple_refus(self):
        e = self.env()
        o = FauxOutils(e, notarisation=json.dumps({'id': 'essai', 'status': 'Invalid', 'message': 'refusée'}))
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertNotIn('agrafer', o.etapes())
        self.assertIn('Invalid', str(r.exception))
        self.assertIn('essai', str(r.exception))

    def test_produits_de_la_publication(self):
        o, sortie = self.publier()
        self.assertEqual(os.path.join(self.depot, 'build', 'publication', '0.6.0'), sortie)
        archive = os.path.join(sortie, 'Jalons-0.6.0.zip')
        with open(archive, 'rb') as f:
            somme = hashlib.sha256(f.read()).hexdigest()
        with open(os.path.join(sortie, 'SHA256SUMS'), encoding='utf-8') as f:
            self.assertEqual('%s  Jalons-0.6.0.zip\n' % somme, f.read())
        # Seuls l'archive et la somme sont des produits : le travail (app signée, certificats, exigence) est ailleurs.
        self.assertEqual(['Jalons-0.6.0.zip', 'SHA256SUMS'], sorted(os.listdir(sortie)))
        self.assertTrue(os.path.isdir(os.path.join(self.cache, 'publication', '0.6.0', 'app')))
        assembleur = [c for c in o.appels if os.path.basename(c[0]) == 'bash'][0]
        self.assertEqual('--sortie', assembleur[2])
        self.assertNotIn('--identifiant', assembleur)

    def test_repetition_identite_et_dossier(self):
        o, sortie = self.publier(repetition=True)
        self.assertEqual(os.path.join(self.depot, 'build', 'repetition', '0.6.0'), sortie)
        assembleur = [c for c in o.appels if os.path.basename(c[0]) == 'bash'][0]
        self.assertEqual('io.github.djoko-cli.jalons.repetition', assembleur[assembleur.index('--identifiant') + 1])
        self.assertNotIn('--nom-support', assembleur)
        with zipfile.ZipFile(os.path.join(sortie, 'Jalons-0.6.0.zip')) as z:
            self.assertTrue(all(n.startswith('Jalons-repetition.app/') for n in z.namelist()))

    def test_ad_hoc_en_repetition_sans_notarisation(self):
        o, _ = self.publier(repetition=True, IDENTITE_SIGNATURE='-', NOTARISER='0')
        self.assertEqual(['assembler', 'signer', 'vérifier', 'archiver', 'garder'], o.etapes())
        signatures = [c for c in o.appels if '--force' in c]
        for c in signatures:
            self.assertEqual('-', c[c.index('--sign') + 1])
            self.assertIn('--timestamp=none', c)
        self.assertEqual([], [c for c in o.appels if os.path.basename(c[0]) in ('security', 'openssl')])

    def test_droits_inattendus_refus(self):
        # Les cinq droits du profil sont là, et une exception s'y ajoute : refusée, et nommée.
        for cle in ('com.apple.security.get-task-allow', 'com.apple.security.cs.allow-jit'):
            with self.subTest(cle):
                xml = plistlib.dumps(dict(droits_attendus(), **{cle: True}))
                e = self.env()
                o = FauxOutils(e, droits=xml.decode())
                with sans_bruit(), self.assertRaises(publication.Refus) as r:
                    publication.publier(self.args(), o, e)
                self.assertIn(cle.rsplit('.', 1)[-1], str(r.exception))
                self.assertNotIn('archiver', o.etapes())

    def test_arguments(self):
        a = publication.arguments(['0.6.0', '--repetition'], self.depot)
        self.assertEqual(('0.6.0', True, self.depot), (a.version, a.repetition, a.depot))
        a = publication.arguments(['--repetition', '0.6.0'], self.depot)
        self.assertEqual(('0.6.0', True), (a.version, a.repetition))
        a = publication.arguments(['0.6.0'], self.depot)
        self.assertEqual(('0.6.0', False), (a.version, a.repetition))


# --- Correction 1 de la relecture de la tâche 8 -----------------------------------------------------------------------

SANS_CHIFFRE = 'ABCDEFGHIJ'  # une équipe sans chiffre : seule la règle de sa forme la masque


class TestFormesDuMasque(Base):
    """Un échantillon par forme, testé seul (I4, I5) : une règle supprimée du masque fait échouer son test. Les
    échantillons des formes « équipe » n'ont aucun chiffre, pour que la règle de l'équipe isolée ne masque pas à
    leur place."""

    def masque(self, texte):
        return publication.masquer_identite(texte)

    def assertMasque(self, texte, valeur, marque):
        sortie = self.masque(texte)
        self.assertEqual(0, sortie.count(valeur), 'la valeur survit dans : ' + sortie)
        self.assertIn(marque, sortie)

    def test_forme_equipe_seule_entre_parentheses(self):
        self.assertEqual('(<equipe>)', self.masque('(%s)' % SANS_CHIFFRE))

    def test_forme_equipe_en_tete_d_un_identifiant(self):
        self.assertEqual('<equipe>.com.djoko.x', self.masque(SANS_CHIFFRE + '.com.djoko.x'))

    def test_forme_equipe_isolee_avec_chiffre(self):
        self.assertEqual('equipe <equipe> seule', self.masque('equipe %s seule' % EQUIPE))

    def test_forme_libelle_sans_equipe_pour_chaque_prefixe(self):
        for prefixe in ('Developer ID Application', 'Developer ID Installer', 'Apple Development',
                        'Apple Distribution'):
            with self.subTest(prefixe):
                self.assertEqual('%s: <titulaire>' % prefixe, self.masque('%s: %s' % (prefixe, TITULAIRE)))

    def test_forme_libelle_avec_equipe_pour_chaque_prefixe(self):
        for prefixe in ('Developer ID Application', 'Developer ID Installer', 'Apple Development',
                        'Apple Distribution'):
            with self.subTest(prefixe):
                self.assertEqual('%s: <titulaire> (<equipe>)' % prefixe,
                                 self.masque('%s: %s (%s)' % (prefixe, TITULAIRE, EQUIPE)))

    def test_forme_team_identifier(self):
        for texte in ('TeamIdentifier=%s', 'TeamIdentifier = %s', '"teamId": "%s"', 'teamID=%s', 'Team ID: %s',
                      'certificate leaf[subject.OU] = %s'):
            with self.subTest(texte):
                self.assertMasque(texte % SANS_CHIFFRE, SANS_CHIFFRE, '<equipe>')

    def test_forme_echappement_retire_avant_les_motifs(self):
        self.assertEqual('X=Y', self.masque('X\\=Y'))
        self.assertMasque('TeamIdentifier\\=%s' % SANS_CHIFFRE, SANS_CHIFFRE, 'TeamIdentifier=<equipe>')

    def test_forme_champs_o_ou_uid_d_un_certificat(self):
        self.assertMasque('subject=UID=%s,OU=%s,O=%s,C=FR' % (SANS_CHIFFRE, SANS_CHIFFRE, TITULAIRE),
                          TITULAIRE, 'C=FR')
        self.assertEqual(0, self.masque('UID=%s' % SANS_CHIFFRE).count(SANS_CHIFFRE))
        self.assertEqual(0, self.masque('OU=%s' % SANS_CHIFFRE).count(SANS_CHIFFRE))
        self.assertEqual(0, self.masque('O=%s' % TITULAIRE).count(TITULAIRE))
        self.assertEqual(0, self.masque('Subject: O = %s, C = FR' % TITULAIRE).count(TITULAIRE))

    def test_forme_empreintes_de_40_et_de_64_caracteres(self):
        sha1, sha256 = EMPREINTE, EMPREINTE + EMPREINTE[:24]
        for hexa in (sha1, sha1.lower(), sha256, sha256.lower()):
            with self.subTest(len(hexa)):
                self.assertEqual('empreinte <empreinte> fin', self.masque('empreinte %s fin' % hexa))
        deux_points = ':'.join(sha1[i:i + 2] for i in range(0, 40, 2))
        self.assertEqual('<empreinte>', self.masque(deux_points))

    def test_forme_courriel(self):
        self.assertEqual('ecrire a <courriel> svp', self.masque('ecrire a %s svp' % COURRIEL))

    def test_un_texte_ordinaire_reste_intact(self):
        texte = 'app assemblée : Jalons-repetition.app (12 fichiers) version 0.6.0 sha256 abc123'
        self.assertEqual(texte, self.masque(texte))

    def test_valeurs_de_la_liste_masquees_en_complement(self):
        publication.definir_valeurs_masquees([b'ZQXMOTIF', b'ab'])  # « ab » est trop court pour être masqué
        sortie = self.masque('le zqxmotif-dossier et ab restent : ZQXMOTIF')
        self.assertEqual(0, sortie.lower().count('zqxmotif'))
        self.assertIn('<masqué>', sortie)
        self.assertIn(' ab ', sortie)
        publication.definir_valeurs_masquees([])
        self.assertEqual('ZQXMOTIF', self.masque('ZQXMOTIF'))

    def test_publier_charge_les_valeurs_de_la_liste_dans_le_masque(self):
        self.ecrire_liste('ZQXMOTIF')
        e = self.env()
        o = FauxOutils(e, echecs={'codesign': (1, '', 'echec avec ZQXMOTIF dedans')})
        erreur = io.StringIO()
        with sans_bruit(), contextlib.redirect_stderr(erreur):
            self.assertEqual(1, publication.main(['0.6.0'], o, e, self.depot, self.cache))
        self.assertEqual(0, erreur.getvalue().lower().count('zqxmotif'))
        self.assertIn('<masqué>', erreur.getvalue())

    def test_exception_imprevue_n_affiche_que_son_type(self):
        erreur = io.StringIO()
        with mock.patch.object(publication, 'publier', side_effect=RuntimeError('SORTIEBRUTE ' + PLANTE)), \
                contextlib.redirect_stderr(erreur):
            self.assertEqual(1, publication.main(['0.6.0'], None, self.env(), self.depot, self.cache))
        self.assertIn('RuntimeError', erreur.getvalue())
        self.assertEqual(0, erreur.getvalue().count('SORTIEBRUTE'))
        self.assertEqual([], vu(erreur.getvalue()))
        self.assertNotIn('Traceback', erreur.getvalue())

    def test_echec_d_openssl_ou_de_security_est_un_refus_sans_leur_sortie(self):
        for outil in ('security', 'openssl', ('security', 'find-identity'), ('security', 'find-certificate'),
                      ('openssl', '-subject'), ('openssl', '-text')):
            with self.subTest(outil):
                e = self.env()
                o = FauxOutils(e, echecs={outil: (1, 'SORTIEBRUTE ' + PLANTE, 'SORTIEBRUTE ' + PLANTE)})
                with sans_bruit(), self.assertRaises(publication.Refus) as r:
                    publication.publier(self.args(), o, e)
                self.assertEqual(0, str(r.exception).count('SORTIEBRUTE'))
                self.assertEqual([], vu(str(r.exception)))
                self.assertNotIn('assembler', o.etapes())


class TestGardeCorrection1(Base):
    def test_garde_une_valeur_de_la_liste_dans_un_nom_n_est_jamais_recopiee(self):
        # C1 : le contenu porte un chemin personnel (motif testé en premier), le nom porte une valeur de la liste.
        self.ecrire_liste('ZQXMOTIF')
        ressources = {'Contents/Resources/notes-ZQXMOTIF.txt': CHEMIN_PERSO.encode(),
                      'Contents/Resources/ZQXMOTIF-dossier/y.txt': CHEMIN_PERSO.encode()}
        e = self.env()
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), FauxOutils(e, ressources=ressources), e)
        self.assertEqual(0, str(r.exception).lower().count('zqxmotif'), 'une valeur de la liste est recopiée')
        self.assertIn('(un nom de fichier)', str(r.exception))

    def test_garde_chemins_personnels_un_nom_qui_porte_une_valeur_est_tu(self):
        dossier = os.path.join(self.tmp, 'copie')
        os.makedirs(os.path.join(dossier, 'ZQXMOTIF-dossier'))
        with open(os.path.join(dossier, 'ZQXMOTIF-dossier', 'y.txt'), 'w') as f:
            f.write(CHEMIN_PERSO)
        motifs = [(b'/Us' + b'ers/', 'un chemin personnel'), (b'ZQXMOTIF', 'une valeur (ligne 2)')]
        trouves = publication.chemins_personnels(dossier, motifs)
        self.assertEqual(2, len(trouves))  # le dossier (son nom) et le fichier (le nom du dossier dans son chemin)
        for rel, quoi in trouves:
            self.assertEqual(0, (rel + quoi).lower().count('zqxmotif'))

    def test_garde_retrait_rate_ne_recopie_pas_une_valeur_de_la_liste(self):
        self.ecrire_liste('ZQXMOTIF')
        e = self.env()
        o = FauxOutils(e, retrait_rate=True, ressources={'Contents/MacOS/ZQXMOTIF-outil': b'x'})
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('ne se retire pas', str(r.exception))
        self.assertEqual(0, str(r.exception).lower().count('zqxmotif'))

    def test_garde_entree_appledouble_dans_l_archive_refus(self):
        # C2 : les attributs étendus d'une copie extraite ne se lisent pas ; l'archive finale ne doit pas en porter.
        for entree in ('Jalons.app/Contents/Resources/._icone.icns', '__MACOSX/Jalons.app/x', '._a'):
            with self.subTest(entree):
                e = self.env()
                o = FauxOutils(e, entrees_zip={entree: b'attributs'})
                with sans_bruit(), self.assertRaises(publication.Refus) as r:
                    publication.publier(self.args(), o, e)
                self.assertIn('AppleDouble', str(r.exception))
                self.assertFalse(os.path.exists(os.path.join(self.depot, 'build', 'publication', '0.6.0')))

    def test_garde_une_archive_sans_appledouble_passe(self):
        _, sortie = self.publier(FauxOutils(self.env(), entrees_zip={'Jalons.app/Contents/Resources/a._b': b'x'}))
        self.assertTrue(os.path.isfile(os.path.join(sortie, 'Jalons-0.6.0.zip')))


class TestNotarisationJson(Base):
    def refuse(self, notarisation):
        e = self.env()
        o = FauxOutils(e, notarisation=notarisation)
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertNotIn('agrafer', o.etapes())
        return str(r.exception)

    def test_statut_invalid_refus(self):
        texte = self.refuse(json.dumps({'id': 'abc-123', 'status': 'Invalid', 'message': 'Archive rejetée'}))
        for fragment in ('abc-123', 'Invalid', 'Archive rejetée'):
            self.assertIn(fragment, texte)

    def test_message_avec_un_faux_titulaire_sort_masque_avant_toute_coupe(self):
        # L'empreinte chevauche la limite de 500 caractères : coupée avant le masque, il en resterait un morceau.
        message = 'x' * 455 + ' ' + EMPREINTE.lower() + ' ' + NOM_COMPLET + ' ' + COURRIEL
        texte = self.refuse(json.dumps({'id': 'abc', 'status': 'Invalid', 'message': message}))
        self.assertEqual([], vu(texte), texte)
        self.assertIsNone(re.search(r'[0-9a-fA-F]{10}', texte), 'un morceau d\'empreinte survit : ' + texte)
        self.assertIn('<empreinte>', texte)
        self.assertLessEqual(len(texte), 700)

    def test_sortie_qui_n_est_pas_du_json_refus_sans_la_recopier(self):
        texte = self.refuse('  status: Accepted\n SORTIEBRUTE ' + PLANTE)
        self.assertEqual(0, texte.count('SORTIEBRUTE'))
        self.assertEqual([], vu(texte))

    def test_statut_absent_ou_different_refus(self):
        for brut in (json.dumps({'id': 'a'}), json.dumps({'id': 'a', 'status': 'accepted'}), json.dumps([1])):
            with self.subTest(brut):
                self.refuse(brut)


class TestProduitsEtTravail(Base):
    def test_evaluation_en_echec_aucune_archive_dans_les_produits(self):
        # I2 : spctl refuse l'app ; l'archive n'a pas passé la garde, elle ne doit pas être dans les produits.
        e = self.env()
        o = FauxOutils(e, echecs={'spctl': (3, '', 'rejected')})
        with sans_bruit(), self.assertRaises(publication.EchecCommande):
            publication.publier(self.args(), o, e)
        produits = os.path.join(self.depot, 'build', 'publication', '0.6.0')
        self.assertEqual([], [n for n in (os.listdir(produits) if os.path.isdir(produits) else [])])
        # Seule la garde de l'archive de soumission a eu lieu, pas celle de l'archive finale.
        self.assertEqual(1, o.etapes().count('garder'))

    def test_garde_refusee_rien_dans_les_produits(self):
        o = FauxOutils(self.env(), ressources={'Contents/Resources/r.json': CHEMIN_PERSO.encode()})
        e = self.env()
        with sans_bruit(), self.assertRaises(publication.Refus):
            publication.publier(self.args(), o, e)
        self.assertFalse(os.path.exists(os.path.join(self.depot, 'build', 'publication', '0.6.0')))

    def test_tout_le_travail_est_sous_la_racine_injectee(self):
        o, sortie = self.publier()
        travail = os.path.join(self.cache, 'publication', '0.6.0')
        assembleur = [c for c in o.appels if os.path.basename(c[0]) == 'bash'][0]
        self.assertTrue(assembleur[assembleur.index('--sortie') + 1].startswith(travail + os.sep))
        for c in o.appels:
            if os.path.basename(c[0]) in ('ditto', 'codesign'):
                for x in c[1:]:
                    if x.startswith(self.depot):
                        self.fail('un outil travaille dans le dépôt : ' + os.path.basename(c[0]))
        self.assertEqual([], [n for n in os.listdir(sortie) if n not in ('SHA256SUMS', 'Jalons-0.6.0.zip')])

    def test_repetition_travail_et_produits_separes(self):
        o, sortie = self.publier(repetition=True)
        self.assertTrue(os.path.isdir(os.path.join(self.cache, 'repetition', '0.6.0', 'app')))
        self.assertEqual(['Jalons-0.6.0.zip', 'SHA256SUMS'], sorted(os.listdir(sortie)))

    def test_la_racine_du_travail_par_defaut_est_dans_les_caches_de_l_utilisateur(self):
        a = publication.arguments(['0.6.0'], self.depot)
        self.assertTrue(a.racine_travail.endswith(os.path.join('Library', 'Caches', 'jalons-build')))
        a = publication.arguments(['0.6.0'], self.depot, self.cache)
        self.assertEqual(self.cache, a.racine_travail)


class TestOutilsNonRemplacables(Base):
    def test_hors_repetition_une_variable_de_remplacement_est_refusee_avant_tout_appel(self):
        for nom in ('CODESIGN', 'SECURITY', 'OPENSSL', 'DITTO', 'XCRUN', 'SPCTL', 'STRIP', 'GARDE_LISTE'):
            with self.subTest(nom):
                e = self.env(**{nom: '/usr/bin/true'})
                o = FauxOutils(e)
                with sans_bruit(), self.assertRaises(publication.Refus) as r:
                    publication.publier(self.args(), o, e)
                self.assertIn(nom, str(r.exception))
                self.assertEqual([], o.appels)

    def test_developer_dir_est_refuse_hors_repetition_et_accepte_en_repetition(self):
        e = self.env(DEVELOPER_DIR='/essai/Developer')
        o = FauxOutils(e)
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('DEVELOPER_DIR', str(r.exception))
        self.assertEqual([], o.appels)
        o, _ = self.publier(repetition=True, DEVELOPER_DIR='/essai/Developer')
        self.assertTrue(o.appels)

    def test_les_outils_s_appellent_par_chemin_absolu(self):
        o = publication.Outils({})
        attendus = {'codesign': '/usr/bin/codesign', 'security': '/usr/bin/security', 'ditto': '/usr/bin/ditto',
                    'xcrun': '/usr/bin/xcrun', 'spctl': '/usr/sbin/spctl', 'openssl': '/usr/bin/openssl'}
        for attribut, chemin in attendus.items():
            self.assertEqual(chemin, getattr(o, attribut))
            self.assertTrue(os.path.isfile(chemin), chemin)  # présent sur la machine (jamais lancé ici)

    def test_les_variables_ne_remplacent_les_outils_qu_en_repetition(self):
        e = {'XCRUN': '/essai/xcrun', 'GARDE_LISTE': '/essai/liste'}
        self.assertEqual('/usr/bin/xcrun', publication.Outils(e).xcrun)
        self.assertEqual('/essai/xcrun', publication.Outils(e, remplacables=True).xcrun)

    def test_l_assembleur_s_appelle_par_chemin_absolu(self):
        o, _ = self.publier()
        self.assertEqual('/bin/bash', [c for c in o.appels if c[1].endswith('build-app.sh')][0][0])

    def test_en_repetition_la_liste_de_remplacement_est_honoree(self):
        autre = os.path.join(self.tmp, 'autre-liste.txt')
        with open(autre, 'w', encoding='utf-8') as f:
            f.write('ZQXMOTIF\n')
        e = self.env(GARDE_LISTE=autre, IDENTITE_SIGNATURE='-', NOTARISER='0')
        o = FauxOutils(e, ressources={'Contents/Resources/n.txt': b'avec zqxmotif'})
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(True), o, e)
        self.assertIn('ligne 1', str(r.exception))


class TestStripEtVersion(Base):
    def test_strip_precede_la_premiere_signature_de_chaque_binaire(self):
        o, _ = self.publier()
        strips = [i for i, c in enumerate(o.appels) if os.path.basename(c[0]) == 'strip']
        self.assertEqual(1, len(strips))
        self.assertEqual(['-S'], o.appels[strips[0]][1:2])
        binaire = o.appels[strips[0]][-1]
        self.assertTrue(binaire.endswith('Contents/MacOS/Jalons'))
        signatures = [i for i, c in enumerate(o.appels) if '--force' in c and c[-1] == binaire]
        self.assertEqual(1, len(signatures))
        self.assertLess(strips[0], signatures[0])
        # Jamais sur le paquet lui-même.
        self.assertEqual([], [c for c in o.appels if os.path.basename(c[0]) == 'strip' and c[-1].endswith('.app')])

    def test_strip_est_un_outil_remplacable_seulement_en_repetition(self):
        self.assertEqual('/usr/bin/strip', publication.Outils({}).strip)
        self.assertEqual('/usr/bin/strip', publication.Outils({'STRIP': '/essai/strip'}).strip)
        self.assertEqual('/essai/strip', publication.Outils({'STRIP': '/essai/strip'}, remplacables=True).strip)
        e = self.env(STRIP='/usr/bin/true')
        o = FauxOutils(e)
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('STRIP', str(r.exception))
        self.assertEqual([], o.appels)

    def test_version_du_code_differente_refus_avant_tout_appel(self):
        e = self.env()
        o = FauxOutils(e, version_code='0.5.9')
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('VERSION dans scripts/build-app.sh', str(r.exception))
        self.assertEqual([], o.appels)

    def test_arbre_modifie_refus_avant_tout_appel(self):
        e = self.env()
        o = FauxOutils(e, arbre=' M scripts/build-app.sh\n')
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('arbre modifié', str(r.exception))
        self.assertEqual([], o.appels)

    def test_arbre_illisible_refus(self):
        e = self.env()
        o = FauxOutils(e, arbre=None)
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('arbre', str(r.exception))

    def test_repetition_accepte_la_version_dev_et_un_arbre_modifie(self):
        for version_code in ('0.6.0', '0.6.0-dev'):
            with self.subTest(version_code):
                e = self.env()
                o = FauxOutils(e, version_code=version_code, arbre=' M fichier\n')
                with sans_bruit():
                    publication.publier(self.args(True), o, e)
                self.assertIn('signer', o.etapes())

    def test_repetition_refuse_d_autres_chiffres(self):
        for version_code in ('0.6.1', '0.6.1-dev', '0.5.0', '0.6.0-beta', ''):
            with self.subTest(version_code):
                e = self.env()
                o = FauxOutils(e, version_code=version_code)
                with sans_bruit(), self.assertRaises(publication.Refus):
                    publication.publier(self.args(True), o, e)
                self.assertEqual([], o.appels)

    def test_hors_repetition_la_version_dev_est_refusee(self):
        e = self.env()
        o = FauxOutils(e, version_code='0.6.0-dev')
        with sans_bruit(), self.assertRaises(publication.Refus):
            publication.publier(self.args(), o, e)

    def test_lecture_reelle_de_la_version_du_code(self):
        dossier = os.path.join(self.depot, 'scripts')
        os.makedirs(dossier)
        with open(os.path.join(dossier, 'build-app.sh'), 'w', encoding='utf-8') as f:
            # Une variable voisine dont le nom finit par VERSION ne doit pas être prise pour la version.
            f.write('#!/bin/bash\nMIN_VERSION="9.9.9"\nVERSION="1.2.3"\n')
        self.assertEqual('1.2.3', publication.Outils({}).version_du_code(self.depot))

    def test_garde_avant_l_envoi_a_apple(self):
        e = self.env()
        o = FauxOutils(e, ressources={'Contents/Resources/r.json': CHEMIN_PERSO.encode()})
        with sans_bruit(), self.assertRaises(publication.Refus):
            publication.publier(self.args(), o, e)
        self.assertEqual([], [c for c in o.appels if c[1:3] == ['notarytool', 'submit']])
        self.assertFalse(os.path.exists(os.path.join(self.cache, 'publication', '0.6.0', 'soumission.zip')))

    def test_masque_les_deux_points_echappes(self):
        masque = publication.masquer_identite('CN\\=Developer ID Application\\: %s (%s)' % (TITULAIRE, EQUIPE))
        self.assertEqual([], vu(masque), masque)


class TestProfil(Base):
    """Le profil Developer ID : lu, contrôlé par sa nature, embarqué, et les droits qu'on en tire (tâche 7)."""

    def refuse(self, o):
        """La publication refusée par le profil : avant toute construction. Rend le message, qui ne dit rien de
        l'identité."""
        e = self.env()
        with sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertEqual([], vu(str(r.exception)), 'le refus recopie une valeur')
        self.assertNotIn('assembler', o.etapes())
        self.assertNotIn('signer', o.etapes())
        return str(r.exception)

    def refuse_pour(self, quoi, **parametres):
        return self.refuse(FauxOutils(self.env(), profil=profil_essai(**parametres), **quoi))

    def test_profil_absent_refus(self):
        os.remove(self.profil)
        message = self.refuse(FauxOutils(self.env()))
        self.assertIn('PROFIL_APPROVISIONNEMENT', message)
        # Sans la variable : le profil par défaut, lu dans le dossier de l'utilisateur (ici un dossier d'essai vide).
        self.assertEqual('~/Library/Developer/Jalons/developer-id.provisionprofile', publication.PROFIL_DEFAUT)
        e = self.env()
        del e['PROFIL_APPROVISIONNEMENT']
        o = FauxOutils(e)
        with mock.patch.object(publication.os.path, 'expanduser', lambda c: c.replace('~', self.tmp, 1)), \
                sans_bruit(), self.assertRaises(publication.Refus) as r:
            publication.publier(self.args(), o, e)
        self.assertIn('PROFIL_APPROVISIONNEMENT', str(r.exception))
        self.assertNotIn('assembler', o.etapes())

    def test_profil_de_developpement_refus(self):
        # Un profil de développement (appareils listés, ou plateforme autre) n'est pas un Developer ID.
        for nom, parametres in (('ProvisionsAllDevices faux', {'ProvisionsAllDevices': False}),
                                ('ProvisionsAllDevices absent', {'retirer': ('ProvisionsAllDevices',)}),
                                ('ProvisionedDevices présent', {'ProvisionedDevices': ['appareil-1']})):
            with self.subTest(nom):
                self.assertIn('profil de développement', self.refuse_pour({}, **parametres))
        for nom, parametres in (('plateforme iOS', {'Platform': ['iOS']}), ('plateforme absente', {'retirer': ('Platform',)})):
            with self.subTest(nom):
                self.assertIn('OSX', self.refuse_pour({}, **parametres))

    def test_profil_d_un_autre_certificat_refus(self):
        self.assertIn('empreinte', self.refuse_pour({}, DeveloperCertificates=[b'un autre certificat']))
        # Autre chose qu'un certificat unique : rien, du texte, deux certificats, une chaîne au lieu d'une liste.
        for nom, parametres in (('absent', {'retirer': ('DeveloperCertificates',)}), ('vide', {'DeveloperCertificates': []}),
                                ('du texte', {'DeveloperCertificates': ['certificat-essai']}),
                                ('un texte parmi deux', {'DeveloperCertificates': [CERTIFICAT_ESSAI, 'autre']}),
                                ('pas une liste', {'DeveloperCertificates': CERTIFICAT_ESSAI})):
            with self.subTest(nom):
                self.assertIn('au moins un certificat', self.refuse_pour({}, **parametres))

    def test_rotation_du_certificat_profil_a_deux_certificats_accepte(self):
        # C36 : une rotation (le profil porte l'ancien et le nouveau certificat) ne refuse pas la publication, dans
        # les deux ordres ; la fin lue est celle du certificat qui signe, pas celle de l'autre (déjà échue ici).
        echu = {b'autre': MAINTENANT - datetime.timedelta(days=1)}
        for nom, certificats in (('nouveau en second', [b'autre', CERTIFICAT_ESSAI]),
                                 ('nouveau en premier', [CERTIFICAT_ESSAI, b'autre'])):
            with self.subTest(nom):
                o = FauxOutils(self.env(), profil=profil_essai(DeveloperCertificates=certificats), fins_certificats=echu)
                self.publier(o)
                self.assertIn('signer', o.etapes())
        # Deux certificats dont aucun n'est celui de l'identité : refus par l'empreinte.
        with self.subTest('aucun ne signe'):
            self.assertIn('empreinte', self.refuse_pour({}, DeveloperCertificates=[b'un', b'deux']))
        # La fin du certificat qui signe compte : échue, elle refuse même si l'autre est lointaine.
        with self.subTest('celui qui signe est échu'):
            o = FauxOutils(self.env(), profil=profil_essai(DeveloperCertificates=[b'autre', CERTIFICAT_ESSAI]),
                           fins_certificats={CERTIFICAT_ESSAI: MAINTENANT - datetime.timedelta(seconds=1)})
            self.assertIn('le certificat du profil est expiré', self.refuse(o))

    def test_profil_lu_une_seule_fois(self):
        # C33 : le fichier change après la lecture par security cms ; le profil embarqué est celui qui a été contrôlé.
        def change():
            with open(self.profil, 'wb') as f:
                f.write(b'profil change apres le controle')
        o, _ = self.publier(FauxOutils(self.env(), apres_cms=change))
        self.assertEqual([CONTENU_PROFIL], o.contenus_cms)
        embarque = os.path.join(self.cache, 'publication', '0.6.0', 'app', 'Jalons.app', 'Contents',
                                'embedded.provisionprofile')
        with open(embarque, 'rb') as f:
            self.assertEqual(CONTENU_PROFIL, f.read())

    def test_profil_par_defaut_annonce(self):
        # C38 : sans PROFIL_APPROVISIONNEMENT (ou vide), le profil par défaut est pris, et le dit.
        defaut = os.path.join(self.tmp, 'Library', 'Developer', 'Jalons', 'developer-id.provisionprofile')
        os.makedirs(os.path.dirname(defaut))
        with open(defaut, 'wb') as f:
            f.write(CONTENU_PROFIL)
        for nom, vide in (('absente', False), ('vide', True)):
            with self.subTest(nom):
                e = self.env()
                del e['PROFIL_APPROVISIONNEMENT']
                if vide:
                    e['PROFIL_APPROVISIONNEMENT'] = ''
                sortie = io.StringIO()
                with mock.patch.object(publication.os.path, 'expanduser', lambda c: c.replace('~', self.tmp, 1)), \
                        contextlib.redirect_stdout(sortie):
                    publication.publier(self.args(), FauxOutils(e), e)
                lignes = [l for l in sortie.getvalue().splitlines() if 'PROFIL_APPROVISIONNEMENT' in l]
                self.assertEqual(1, len(lignes), sortie.getvalue())
                self.assertIn('par défaut', lignes[0])
                self.assertNotIn(self.tmp, lignes[0])
        # Posée : rien à dire.
        sortie = io.StringIO()
        with contextlib.redirect_stdout(sortie):
            publication.publier(self.args(), FauxOutils(self.env()), self.env())
        self.assertNotIn('PROFIL_APPROVISIONNEMENT', sortie.getvalue())

    def test_profil_hors_production_refus(self):
        cle = 'com.apple.developer.icloud-container-environment'
        for nom, valeur in (('Development', 'Development'), ('liste Development', ['Development']),
                            ('liste vide', []), ('deux environnements', ['Production', 'Development'])):
            with self.subTest(nom):
                self.assertIn('Production', self.refuse_pour({}, droits_plus={cle: valeur}))
        with self.subTest('absent'):
            self.assertIn('Production', self.refuse_pour({}, droits_retirer=(cle,)))
        # Production, en chaîne ou en liste, est accepté.
        for valeur in ('Production', ['Production']):
            with self.subTest('accepté', valeur=valeur):
                o = FauxOutils(self.env(), profil=profil_essai(droits_plus={cle: valeur}))
                self.publier(o)
                self.assertIn('signer', o.etapes())

    def test_profil_sans_conteneur_refus(self):
        ids = 'com.apple.developer.icloud-container-identifiers'
        services = 'com.apple.developer.icloud-services'
        # Le conteneur : absent, vide, ou un autre.
        for nom, parametres in (('conteneur absent', {'droits_retirer': (ids,)}),
                                ('conteneur vide', {'droits_plus': {ids: []}}),
                                ('autre conteneur', {'droits_plus': {ids: ['iCloud.exemple.autre']}})):
            with self.subTest(nom):
                self.assertIn('conteneur', self.refuse_pour({}, **parametres))
        # Les services : sans CloudKit ni « * ».
        for nom, parametres in (('autres services', {'droits_plus': {services: ['KeyValueStorage']}}),
                                ('services absents', {'droits_retirer': (services,)})):
            with self.subTest(nom):
                self.assertIn('CloudKit', self.refuse_pour({}, **parametres))
        # CloudKit en liste, ou « * » : accepté.
        with self.subTest('CloudKit en liste'):
            self.publier(FauxOutils(self.env(), profil=profil_essai(droits_plus={services: ['CloudKit']})))
        # L'identifiant d'app : une autre app, ou une autre équipe que celle du profil.
        app = 'com.apple.application-identifier'
        for nom, valeur in (('autre app', EQUIPE + '.exemple.autre'), ('autre équipe', 'ZZZZZ99999.' + IDENTIFIANT_APP),
                            ('sans équipe', IDENTIFIANT_APP)):
            with self.subTest(nom):
                self.assertIn('application-identifier', self.refuse_pour({}, droits_plus={app: valeur}))

    def test_profil_expire_refus(self):
        self.assertIn('le profil est expiré', self.refuse_pour({}, ExpirationDate=MAINTENANT - datetime.timedelta(seconds=1)))
        with self.subTest('sans date'):
            self.assertIn('le profil', self.refuse_pour({}, retirer=('ExpirationDate',)))

    def test_certificat_expire_refus(self):
        message = self.refuse(FauxOutils(self.env(), fin_certificat=MAINTENANT - datetime.timedelta(seconds=1)))
        self.assertIn('le certificat du profil est expiré', message)
        # Un échec d'openssl est un refus qui ne recopie pas sa sortie.
        message = self.refuse(FauxOutils(self.env(), echecs={('openssl', '-enddate'): (1, 'SORTIEBRUTE ' + PLANTE, '')}))
        self.assertEqual(0, message.count('SORTIEBRUTE'))

    def test_certificat_proche_de_son_echeance_avertit(self):
        for nom, parametres, mot, jours in (
                ('certificat', {'fin_certificat': MAINTENANT + datetime.timedelta(days=30)}, 'le certificat du profil', 30),
                ('profil', {'profil': profil_essai(ExpirationDate=MAINTENANT + datetime.timedelta(days=12))},
                 'le profil', 12)):
            with self.subTest(nom):
                e = self.env()
                sortie = io.StringIO()
                with contextlib.redirect_stdout(sortie):
                    produits = publication.publier(self.args(), FauxOutils(e, **parametres), e)
                self.assertIn('avertissement', sortie.getvalue())
                self.assertIn('%s expire dans %d jours' % (mot, jours), sortie.getvalue())
                self.assertTrue(os.path.isfile(os.path.join(produits, 'Jalons-0.6.0.zip')))  # la publication continue
        # Loin de l'échéance : aucun avertissement.
        e = self.env()
        sortie = io.StringIO()
        with contextlib.redirect_stdout(sortie):
            publication.publier(self.args(), FauxOutils(e, fin_certificat=MAINTENANT + datetime.timedelta(days=120)), e)
        self.assertNotIn('avertissement', sortie.getvalue())

    def test_profil_embarque_avant_la_signature(self):
        o, _ = self.publier()
        appels = [(i, os.path.basename(c[0]), c) for i, c in enumerate(o.appels)]
        cms = [i for i, nom, c in appels if nom == 'security' and c[1] == 'cms']
        fin = [i for i, nom, c in appels if nom == 'openssl' and '-enddate' in c]
        assembler = [i for i, nom, c in appels if nom == 'bash']
        self.assertEqual(1, len(cms), 'security cms doit passer une fois')
        self.assertTrue(fin, 'la fin du certificat doit se lire')
        self.assertEqual(['cms', '-D', '-i'], o.appels[cms[0]][1:4])
        self.assertEqual([CONTENU_PROFIL], o.contenus_cms)   # le fichier lu est le profil, quel que soit son chemin
        # Les vérifications, profil compris, précèdent l'assemblage.
        self.assertLess(cms[0], assembler[0])
        self.assertLess(fin[0], assembler[0])
        # strip passe avant le profil ; chaque signature trouve le profil déjà embarqué et le fichier de droits écrit.
        self.assertEqual([False], o.profil_au_strip)
        self.assertEqual(2, len(o.signatures))
        for code, profil_present, droits_present in o.signatures:
            self.assertTrue(profil_present, 'le profil n\'est pas embarqué à la signature de ' + os.path.basename(code))
            self.assertTrue(droits_present, 'aucun fichier de droits à la signature de ' + os.path.basename(code))
        embarque = os.path.join(self.cache, 'publication', '0.6.0', 'app', 'Jalons.app', 'Contents',
                                'embedded.provisionprofile')
        with open(embarque, 'rb') as f:
            self.assertEqual(CONTENU_PROFIL, f.read())

    def test_droits_tires_du_profil_et_seuls(self):
        o, _ = self.publier()
        self.assertEqual(2, len(o.droits_vus))
        for droits in o.droits_vus:
            self.assertEqual(droits_attendus(), droits)  # les cinq clés, ni plus ni moins (pas keychain-access-groups)
        # La fonction elle-même : les identifiants du profil, le reste fixé ; « * » devient CloudKit.
        self.assertEqual(droits_attendus(), publication.droits_du_profil(profil_essai()))
        cle = 'com.apple.developer.icloud-container-environment'
        self.assertEqual(droits_attendus(), publication.droits_du_profil(profil_essai(droits_plus={cle: ['Production']})))

    def test_droits_signes_en_trop_refus(self):
        # Les droits relus sur l'app signée ne sont pas les cinq : refus, avant l'archive.
        en_trop = dict(droits_attendus(), **{'keychain-access-groups': ['%s.*' % EQUIPE]})
        sans_un = {k: v for k, v in droits_attendus().items() if k != 'com.apple.developer.team-identifier'}
        change = dict(droits_attendus(), **{'com.apple.developer.icloud-container-environment': 'Development'})
        for nom, droits in (('keychain-access-groups en trop', en_trop), ('une clé en moins', sans_un),
                            ('une valeur changée', change), ('aucun droit', {})):
            with self.subTest(nom):
                e = self.env()
                o = FauxOutils(e, droits=plistlib.dumps(droits).decode() if droits else '')
                with sans_bruit(), self.assertRaises(publication.Refus) as r:
                    publication.publier(self.args(), o, e)
                self.assertIn('droits', str(r.exception))
                self.assertEqual([], vu(str(r.exception)))
                self.assertNotIn('archiver', o.etapes())
        with self.subTest('keychain-access-groups nommé'):
            e = self.env()
            with sans_bruit(), self.assertRaises(publication.Refus) as r:
                publication.publier(self.args(), FauxOutils(e, droits=plistlib.dumps(en_trop).decode()), e)
            self.assertIn('keychain-access-groups', str(r.exception))
        # Le profil embarqué doit rester identique, octet pour octet, à la source.
        with self.subTest('profil embarqué altéré'):
            e = self.env()
            o = FauxOutils(e, alterer_profil=True)
            with sans_bruit(), self.assertRaises(publication.Refus) as r:
                publication.publier(self.args(), o, e)
            self.assertIn('profil embarqué', str(r.exception))
            self.assertNotIn('archiver', o.etapes())

    def test_plist_des_droits_en_600_hors_du_depot(self):
        ouvertures = []
        reel = os.open

        def noter(chemin, drapeaux, mode=0o777, *suite, **nommes):
            ouvertures.append((str(chemin), mode))
            return reel(chemin, drapeaux, mode, *suite, **nommes)

        o = FauxOutils(self.env())
        with mock.patch.object(publication.os, 'open', noter):
            self.publier(o)
        signature = [c for c in o.appels if os.path.basename(c[0]) == 'codesign' and '--force' in c][0]
        self.assertIn('--entitlements', signature)
        plist = signature[signature.index('--entitlements') + 1]
        # Dans le dossier de travail (hors du dépôt, hors des produits), jamais dans le dépôt.
        self.assertTrue(plist.startswith(os.path.join(self.cache, 'publication', '0.6.0') + os.sep), plist)
        self.assertFalse(plist.startswith(self.depot))
        self.assertEqual(0o600, os.stat(plist).st_mode & 0o777)
        # Le fichier naît en 600 : créé par os.open avec ce mode, avant d'être rempli.
        self.assertIn((plist, 0o600), ouvertures)
        with open(plist, 'rb') as f:
            self.assertEqual(droits_attendus(), plistlib.load(f))

    def test_garde_retire_le_profil_embarque(self):
        # Le profil embarqué porte le titulaire et l'équipe (la liste locale les connaît) : il est retiré de la copie
        # que lisent les gardes, celle de soumission comme la finale. Seule la forme notarisée a deux gardes.
        formes = (('publication notarisée : gardes de soumission et finale', {}, False, 2),
                  ('répétition Developer ID sans notarisation : garde finale seule', {'NOTARISER': '0'}, True, 1))
        for nom, plus, repetition, gardes in formes:
            with self.subTest(nom, cas='accepté'):
                o, sortie = self.publier(repetition=repetition, **plus)
                self.assertEqual(gardes, o.etapes().count('garder'))
                with zipfile.ZipFile(os.path.join(sortie, 'Jalons-0.6.0.zip')) as z:
                    profils = [z.read(n) for n in z.namelist() if n.endswith('Contents/embedded.provisionprofile')]
                self.assertEqual([CONTENU_PROFIL], profils)  # le profil est bien dans l'archive, et la garde passe
            with self.subTest(nom, cas='mêmes octets ailleurs'):
                e = self.env(**plus)
                o = FauxOutils(e, ressources={'Contents/Resources/copie.bin': CONTENU_PROFIL})
                with sans_bruit(), self.assertRaises(publication.Refus) as r:
                    publication.publier(self.args(repetition), o, e)
                self.assertIn('copie.bin', str(r.exception))
                self.assertNotIn('embedded.provisionprofile', str(r.exception))
                self.assertEqual([], vu(str(r.exception)))

    def test_repetition_ad_hoc_sans_profil_ni_droits(self):
        # Le profil n'existe même pas : une signature ad hoc ne le lit pas, ne l'embarque pas, ne signe aucun droit.
        os.remove(self.profil)
        o, sortie = self.publier(repetition=True, IDENTITE_SIGNATURE='-', NOTARISER='0')
        self.assertEqual([], [c for c in o.appels if os.path.basename(c[0]) in ('security', 'openssl')])
        for c in o.appels:
            if '--force' in c:
                self.assertNotIn('--entitlements', c)
        self.assertEqual([False, False], [profil for _, profil, _ in o.signatures])
        self.assertEqual([False, False], [droits for _, _, droits in o.signatures])
        with zipfile.ZipFile(os.path.join(sortie, 'Jalons-0.6.0.zip')) as z:
            self.assertEqual([], [n for n in z.namelist() if n.endswith('embedded.provisionprofile')])
        # Le témoin : c'est bien l'identité qui décide. Developer ID, même répétition, et le profil se lit.
        self.assertEqual([], [c for c in o.appels if c[1:2] == ['cms']])
        with open(self.profil, 'wb') as f:
            f.write(CONTENU_PROFIL)
        o2, _ = self.publier(repetition=True, NOTARISER='0')
        self.assertEqual(1, len([c for c in o2.appels if c[1:2] == ['cms']]))

    def test_repetition_developer_id_avec_profil_et_droits(self):
        o, sortie = self.publier(repetition=True, NOTARISER='0')
        self.assertEqual(['assembler', 'signer', 'vérifier', 'archiver', 'garder'], o.etapes())
        self.assertEqual([True, True], [profil for _, profil, _ in o.signatures])
        self.assertEqual([droits_attendus()] * 2, o.droits_vus)
        with zipfile.ZipFile(os.path.join(sortie, 'Jalons-0.6.0.zip')) as z:
            self.assertEqual(CONTENU_PROFIL, z.read('Jalons-repetition.app/Contents/embedded.provisionprofile'))
        # Le profil se contrôle en répétition comme en publication : un profil refusé arrête la répétition.
        e = self.env(NOTARISER='0')
        with sans_bruit(), self.assertRaises(publication.Refus):
            publication.publier(self.args(True), FauxOutils(e, profil=profil_essai(ProvisionsAllDevices=False)), e)


if __name__ == '__main__':
    unittest.main()
