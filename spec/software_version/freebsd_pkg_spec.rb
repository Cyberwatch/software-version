require 'spec_helper'

module SoftwareVersion
  describe FreebsdPkg, :aggregate_failures do
    def pkg(version)
      described_class.new(version)
    end

    def expect_ascending(*versions)
      versions.each_cons(2) { |a, b| expect(pkg(a) < pkg(b)).to be(true), "expected #{a} < #{b}" }
    end

    def expect_equal(*versions)
      versions.each_cons(2) { |a, b| expect(pkg(a) == pkg(b)).to be(true), "expected #{a} == #{b}" }
    end

    it 'compares the port epoch before the version' do
      expect_ascending('1.0.1', '1.0,1')
      expect_ascending('2.0', '1.0,1')
      expect_ascending('2.0,2', '1.0,3')
      expect_equal('1.0', '1.0,0')
    end

    it 'compares the port revision after the version' do
      expect_ascending('1.26.2', '1.26.2_1', '1.26.2_9', '1.26.2_10', '1.26.2,3', '1.26.2_1,3')
      expect_ascending('1.0_1', '1.0.1')
      expect_ascending('1.0.2_5', '1.0.2a')
      expect_ascending('1.2_1', '1.2p1')
      expect_equal('1.0', '1.0_0')
    end

    it 'splits the port revision at the last _' do
      expect_ascending('1.0_2', '1.0_1_2')
    end

    it 'compares the blocks around a + pairwise' do
      expect_ascending('1.0', '1.0+2', '1.0.1')
      expect_ascending('1.0+1+3', '1.0+1+4')
      expect_ascending('1++2', '1+2')
      expect_equal('1.0', '1.0+')
      expect_equal('1.0+1', '1.0.0+1')
      expect_equal('1p1+2', '1p1.0+2')
    end

    it 'reads any other character as a separator, and merges consecutive ones' do
      expect_ascending('1.0.1:2003.09.16', '1.0:2003.09.16')
      expect_equal('1..2', '1.2')
      expect_equal('1.2', '1@2', '1%2', '1!2', '1é2')
      expect_equal('10a1b2', '10a1.b2')
    end

    it 'only keeps what follows the last -, where a package name ends' do
      expect_equal('nginx-1.26.2_1,3', '1.26.2_1,3')
      expect_ascending('2.0-1', '1.0-2')
    end

    it 'reads a trailing ^ as the highest version that starts the same way' do
      expect_ascending('1.0rc1', '1.0', '1.0.999', '1.0p1', '1.0^', '1.1.a1', '1.1')
      expect_ascending('1.0_3', '1.0^')
      expect_ascending('1.0+2', '1.0^')
      expect_ascending('1.0a', '1.0a5', '1.0a^', '1.0b')
      expect_ascending('1.0a1', '1.0a1.5', '1.0a1^', '1.0a2')
      expect_ascending('1.0.5,1', '1.0,1^', '1.1,1')
      expect_ascending('1.0^', '1.0,1')
      expect_ascending('1.0_3^', '1.0_4', '1.0.5_9', '1.0^')
      expect_ascending('1.0_3,1^', '1.0.5_9,1', '1.1,1')
      expect_equal('1.0_3^', '1.0^_3', '1.0_3')
      expect_equal('1.0_3,1^', '1.0_3,1')
      expect_equal('1.0^,1', '1.0,1')
      expect_ascending('9', '^')
      expect_equal('1.0^', '1.0.^')
      expect_equal('1^2', '1.2')
    end

    it 'compares components as numbers, a missing one counting as 0' do
      expect_ascending('2024.01.01', '20240101')
      expect_equal('1.0', '1.0.0')
      expect_equal('', '0')
    end

    it 'counts a leading separator as a component below 0' do
      expect_ascending('.10', '0.10')
      expect_ascending('.10', 'pl1')
    end

    it 'ranks a letter component after a dot as a pre-version' do
      expect_ascending('1.2.a1', '1.2.b1', '1.2.p1', '1.2.rc1', '1.2')
    end

    it 'ranks a letter attached to a component after that component' do
      expect_ascending('1.2', '1.2.5', '1.2a', '1.2b', '1.2p1', '1.2p2', '1.3')
    end

    it 'ranks an attached special word as a pre-version' do
      expect_ascending('1.2pl1', '1.2beta1', '1.2rc1', '1.2', '1.2b1')
      expect_ascending('1.2rc1', '1.2snap1', '1.2')
      expect_ascending('1.2pl', '1.2a')
      expect_equal('1.2alpha1', '1.2.a1')
      expect_equal('1.2snap1', '1.2.s1')
      expect_equal('1.0.0RC8', '1.0.0.rc8')
    end

    it 'ranks pl before every letter' do
      expect_ascending('pl11', 'alpha3')
    end

    it 'reads a word that is not special by its first letter' do
      expect_ascending('1.2', '1.2rcx1')
    end

    it 'ranks a letter without number before the same letter with a number' do
      expect_ascending('1.2a', '1.2a0')
      expect_ascending('1.2pl', '1.2pl0')
      expect_ascending('1.2.a', '1.2.a0')
      expect_ascending('a', 'a0')
    end

    it 'ranks a * component below any other component, ignoring what follows it' do
      expect_ascending('*', '0')
      expect_ascending('2.*', '2pl1', '2alpha3', '2.9f7', '3.*')
      expect_ascending('2.8.6*', '2.8.6')
      expect_ascending('2a*', '2a')
      expect_ascending('1.0beta*', '1.0beta')
      expect_ascending('2.*', '2.*+1', '2.*+2', '2.*+3')
      expect_equal('2.*', '2.*.5', '2.*a')
      expect_equal('2.*+3', '2.*.5+3')
      expect_equal('2.8.6*+1', '2.8.6.*+1')
    end

    it 'ignores the case of letters' do
      expect_equal('1.2A', '1.2a')
    end

    it 'compares with a Version' do
      expect(pkg('1.0') == Version.new('1.0')).to be true
      expect(Version.new('1.0') == pkg('1.0')).to be true
      expect(Version.new('2.0') < pkg('1.0,1')).to be true
      expect(pkg('1.0.5') <= Version.new('1.0^')).to be true
      expect(Version.new('1.0^') >= pkg('1.0p1')).to be true
    end

    context 'with a pkg sorted file' do
      version_lines = fixture('freebsd_pkg_version_sort.txt').split("\n").map { |line| line.split("\t") }
      version_lines.each_with_index do |line, i|
        previous = i.positive? ? "#{version_lines[i - 1].last} < " : ''
        it "compares #{previous}#{line.join(' = ')}" do
          expect_equal(*line)
          expect_ascending(version_lines[i - 1].last, line.first) if i.positive?
        end
      end
    end

    specify '#epoch' do
      expect(pkg('').epoch).to eq 0
      expect(pkg('1.0').epoch).to eq 0
      expect(pkg('1.0,1,2').epoch).to eq 2
      expect(pkg('1.0_1_2,3').epoch).to eq 3
      expect(pkg('1.0,1_2').epoch).to eq 0
    end

    specify '#revision' do
      expect(pkg('').revision).to eq 0
      expect(pkg('1.0').revision).to eq 0
      expect(pkg('1.0_1_2').revision).to eq 2
      expect(pkg('1.0_1,2,3').revision).to eq 1
      expect(pkg('1.0,1_2').revision).to eq 2
    end

    specify '#major, #minor and #patch leave out the port revision and epoch' do
      expect([pkg('1.2_3,1').major, pkg('1.2_3,1').minor, pkg('1.2_3,1').patch]).to eq [1, 2, 0]
    end

    specify '#to_s' do
      expect(pkg('1.0_1,1').to_s).to eq '1.0_1,1'
    end
  end
end
