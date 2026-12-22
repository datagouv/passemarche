# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PublicMarketPresenter, type: :presenter do
  let(:market_type) { create(:market_type, code: 'supplies') }
  let(:public_market) do
    market = build(:public_market)
    market.market_type_codes = [market_type.code]
    market.save!
    market
  end
  let(:presenter) { described_class.new(public_market) }

  let!(:siret_attribute) do
    attr = create(:market_attribute,
      key: 'test_siret',
      category_key: 'test_company_identity',
      subcategory_key: 'test_basic_information',
      mandatory: true)
    market_type.market_attributes << attr
    public_market.market_attributes << attr
    attr
  end

  let!(:criminal_conviction_attribute) do
    attr = create(:market_attribute,
      key: 'test_criminal_conviction',
      category_key: 'test_exclusion_criteria',
      subcategory_key: 'test_criminal_convictions',
      mandatory: true)
    market_type.market_attributes << attr
    public_market.market_attributes << attr
    attr
  end

  let!(:annual_turnover_attribute) do
    attr = create(:market_attribute,
      key: 'test_annual_turnover',
      category_key: 'test_economic_capacity',
      subcategory_key: 'test_financial_data',
      mandatory: false)
    market_type.market_attributes << attr
    public_market.market_attributes << attr
    attr
  end

  let!(:team_presentation_attribute) do
    attr = create(:market_attribute,
      key: 'test_team_presentation',
      category_key: 'test_technical_capacity',
      subcategory_key: 'test_workforce',
      mandatory: false)
    market_type.market_attributes << attr
    public_market.market_attributes << attr
    attr
  end

  describe '#available_mandatory_fields_by_category_and_subcategory' do
    it 'organizes available mandatory fields by category and subcategory' do
      result = presenter.available_mandatory_fields_by_category_and_subcategory
      expect(result).to be_a(Hash)
      expect(result.keys).to include('test_company_identity', 'test_exclusion_criteria')

      company_identity = result['test_company_identity']
      expect(company_identity).to be_a(Hash)
      expect(company_identity['test_basic_information']).to include('test_siret')
    end
  end

  describe '#available_optional_fields_by_category_and_subcategory' do
    it 'organizes available optional fields by category and subcategory' do
      result = presenter.available_optional_fields_by_category_and_subcategory
      expect(result).to be_a(Hash)
      expect(result.keys).to include('test_economic_capacity', 'test_technical_capacity')
    end
  end

  describe '#all_fields_by_category_and_subcategory' do
    it 'organizes all fields by category and subcategory' do
      result = presenter.all_fields_by_category_and_subcategory
      expect(result).to be_a(Hash)

      all_field_keys = result.values.flat_map(&:values).flatten
      expect(all_field_keys).to include('test_siret', 'test_annual_turnover')
    end
  end

  describe '#display_sidemenu?' do
    it 'returns true when there are multiple subcategories' do
      subcategories = { 'sub1' => [], 'sub2' => [] }
      expect(presenter.display_sidemenu?(subcategories)).to be true
    end

    it 'returns false when there is only one subcategory' do
      subcategories = { 'sub1' => [] }
      expect(presenter.display_sidemenu?(subcategories)).to be false
    end
  end

  describe '#market_types_label' do
    it 'returns localized market type codes joined by comma' do
      label = presenter.market_types_label
      expect(label).to be_a(String)
      expect(label).to be_present
    end

    it 'memoizes the result' do
      expect(presenter.market_types_label).to equal(presenter.market_types_label)
    end
  end

  describe '#wizard_steps' do
    it 'returns steps starting with setup, then categories, ending with summary' do
      steps = presenter.wizard_steps
      expect(steps.first).to eq(:setup)
      expect(steps.last).to eq(:summary)
      expect(steps).to include(:test_company_identity)
      expect(steps).to include(:test_exclusion_criteria)
      expect(steps).to include(:test_economic_capacity)
      expect(steps).to include(:test_technical_capacity)
    end

    it 'returns unique category keys as symbols' do
      steps = presenter.wizard_steps
      category_steps = steps[1..-2]
      expect(category_steps).to all(be_a(Symbol))
      expect(category_steps.uniq).to eq(category_steps)
    end

    context 'when the market has lots (mono-type)' do
      before { create(:lot, public_market:) }

      it 'includes :lot_config as the second step' do
        steps = presenter.wizard_steps
        expect(steps).to include(:lot_config)
        expect(steps.index(:lot_config)).to eq(1)
      end

      it 'includes :form_config after :lot_config' do
        steps = presenter.wizard_steps
        expect(steps).to include(:form_config)
        expect(steps.index(:form_config)).to eq(steps.index(:lot_config) + 1)
      end
    end

    context 'when the market has lots of multiple types' do
      let!(:works_type)    { create(:market_type, :works) }
      let!(:services_type) { create(:market_type, :services) }

      let!(:works_attr) do
        attr = create(:market_attribute, key: 'w_attr', category_key: 'cat_w', subcategory_key: 'sub_w')
        works_type.market_attributes << attr
        attr
      end

      before do
        create(:lot, public_market:, market_type: works_type)
        create(:lot, public_market:, market_type: services_type)
        public_market.market_type_codes = %w[works services]
        public_market.save!
      end

      it 'includes :form_config after :lot_config' do
        steps = presenter.wizard_steps
        expect(steps).to include(:form_config)
        expect(steps.index(:form_config)).to eq(steps.index(:lot_config) + 1)
      end

      it 'retourne toutes les catégories disponibles' do
        steps = presenter.wizard_steps
        expect(steps).to include(:form_config)
        expect(steps).to include(:summary)
      end
    end

    context 'when the lot types were sent by the platform' do
      before do
        create(:lot, public_market:)
        public_market.update!(lot_types_locked: true)
      end

      it 'skips :lot_config' do
        expect(presenter.wizard_steps).not_to include(:lot_config)
      end

      it 'goes straight from :setup to :form_config' do
        expect(presenter.wizard_steps.first(2)).to eq(%i[setup form_config])
      end
    end

    context 'when the market has no lots' do
      it 'does not include :lot_config' do
        expect(presenter.wizard_steps).not_to include(:lot_config)
      end

      it 'does not include :form_config' do
        expect(presenter.wizard_steps).not_to include(:form_config)
      end
    end
  end

  describe '#stepper_steps' do
    it 'returns categories plus summary without setup' do
      steps = presenter.stepper_steps
      expect(steps).not_to include(:setup)
      expect(steps.last).to eq(:summary)
      expect(steps).to include(:test_company_identity)
    end
  end

  describe '#parent_category_for' do
    it 'returns the category key when given a category key' do
      expect(presenter.parent_category_for('test_company_identity')).to eq('test_company_identity')
    end

    it 'returns the parent category when given a subcategory key' do
      expect(presenter.parent_category_for('test_basic_information')).to eq('test_company_identity')
    end

    it 'returns nil for blank input' do
      expect(presenter.parent_category_for(nil)).to be_nil
      expect(presenter.parent_category_for('')).to be_nil
    end
  end

  describe '#subcategories_for_category' do
    it 'returns subcategories for a given category' do
      subcategories = presenter.subcategories_for_category('test_company_identity')
      expect(subcategories).to include('test_basic_information')
    end

    it 'returns empty array for blank category' do
      expect(presenter.subcategories_for_category(nil)).to eq([])
      expect(presenter.subcategories_for_category('')).to eq([])
    end
  end

  describe '#mandatory_fields_for_category' do
    it 'returns mandatory fields organized by subcategory' do
      result = presenter.mandatory_fields_for_category('test_company_identity')
      expect(result).to be_a(Hash)
      expect(result['test_basic_information']).to include('test_siret')
    end

    it 'returns empty hash for category with no mandatory fields' do
      result = presenter.mandatory_fields_for_category('test_economic_capacity')
      expect(result).to be_empty
    end

    it 'returns empty hash for blank category' do
      expect(presenter.mandatory_fields_for_category(nil)).to eq({})
      expect(presenter.mandatory_fields_for_category('')).to eq({})
    end
  end

  describe '#optional_fields_for_category' do
    it 'returns optional fields organized by subcategory' do
      result = presenter.optional_fields_for_category('test_economic_capacity')
      expect(result).to be_a(Hash)
      expect(result['test_financial_data']).to include('test_annual_turnover')
    end

    it 'returns empty hash for category with no optional fields' do
      result = presenter.optional_fields_for_category('test_company_identity')
      expect(result).to be_empty
    end

    it 'returns empty hash for blank category' do
      expect(presenter.optional_fields_for_category(nil)).to eq({})
      expect(presenter.optional_fields_for_category('')).to eq({})
    end
  end

  describe '#optional_fields_for_category?' do
    it 'returns true when category has optional fields' do
      expect(presenter.optional_fields_for_category?('test_economic_capacity')).to be true
    end

    it 'returns false when category has no optional fields' do
      expect(presenter.optional_fields_for_category?('test_company_identity')).to be false
    end

    it 'returns false for blank category' do
      expect(presenter.optional_fields_for_category?(nil)).to be false
      expect(presenter.optional_fields_for_category?('')).to be false
    end
  end

  context 'with defense industry enabled' do
    let(:defense_market_type) { create(:market_type, code: 'defense') }
    let(:defense_public_market) do
      market = create(:public_market)
      market.market_type_codes << defense_market_type.code
      market
    end
    let(:defense_presenter) { described_class.new(defense_public_market) }

    let!(:defense_supply_chain_attribute) do
      attr = create(:market_attribute,
        key: 'test_defense_supply_chain',
        category_key: 'test_defense_security',
        subcategory_key: 'test_defense_requirements',
        mandatory: true)
      defense_market_type.market_attributes << attr
      defense_public_market.market_attributes << attr
      attr
    end

    let!(:company_category_attribute) do
      attr = create(:market_attribute,
        key: 'test_company_category',
        category_key: 'test_company_identity',
        subcategory_key: 'test_basic_information',
        mandatory: false)
      defense_market_type.market_attributes << attr
      defense_public_market.market_attributes << attr
      attr
    end

    it 'includes defense fields in mandatory and optional collections' do
      mandatory_keys = defense_presenter.available_mandatory_fields_by_category_and_subcategory.values.flat_map(&:values).flatten
      optional_keys = defense_presenter.available_optional_fields_by_category_and_subcategory.values.flat_map(&:values).flatten

      expect(mandatory_keys).to include('test_defense_supply_chain')
      expect(optional_keys).to include('test_company_category')
    end
  end

  describe '#multi_type_lots?' do
    context 'sans lot' do
      it 'retourne false' do
        expect(presenter.multi_type_lots?).to be false
      end
    end

    context 'avec des lots du même type' do
      let(:works_type) { create(:market_type, :works) }

      before do
        create(:lot, public_market:, market_type: works_type)
        create(:lot, public_market:, market_type: works_type)
      end

      it 'retourne false' do
        expect(presenter.multi_type_lots?).to be false
      end
    end

    context 'avec des lots de types différents' do
      let(:works_type)    { create(:market_type, :works) }
      let(:services_type) { create(:market_type, :services) }

      before do
        create(:lot, public_market:, market_type: works_type)
        create(:lot, public_market:, market_type: services_type)
      end

      it 'retourne true' do
        expect(presenter.multi_type_lots?).to be true
      end
    end
  end

  describe '#lot_market_types' do
    let(:works_type)    { create(:market_type, :works) }
    let(:services_type) { create(:market_type, :services) }

    before do
      create(:lot, public_market:, market_type: works_type)
      create(:lot, public_market:, market_type: services_type)
      create(:lot, public_market:, market_type: works_type)
    end

    it 'retourne les types distincts des lots' do
      expect(presenter.lot_market_types).to match_array([works_type, services_type])
    end
  end

  describe '#scopes' do
    context 'marché mono-type' do
      it 'retourne un tableau vide' do
        expect(presenter.scopes).to be_empty
      end
    end

    context 'marché multi-type (works + services)' do
      let(:works_type)    { create(:market_type, :works) }
      let(:services_type) { create(:market_type, :services) }

      before do
        create(:lot, public_market:, market_type: works_type)
        create(:lot, public_market:, market_type: services_type)
      end

      it 'commence par :commun suivi des codes de type' do
        scopes = presenter.scopes
        expect(scopes.first).to eq(:commun)
        expect(scopes).to include(:works, :services)
      end
    end
  end

  describe '#scopes_for_attribute' do
    let!(:works_type)    { create(:market_type, :works) }
    let!(:services_type) { create(:market_type, :services) }
    let!(:supplies_type) { create(:market_type) }

    let(:multi_market) do
      market = build(:public_market)
      market.market_type_codes = %w[works services]
      market.save!
      market
    end
    let(:multi_presenter) { described_class.new(multi_market) }

    before do
      create(:lot, public_market: multi_market, market_type: works_type)
      create(:lot, public_market: multi_market, market_type: services_type)
    end

    it 'retourne [:commun] pour un attribut lié aux deux types du marché' do
      attr = create(:market_attribute, key: 'common_test', category_key: 'c', subcategory_key: 's')
      works_type.market_attributes << attr
      services_type.market_attributes << attr
      expect(multi_presenter.scopes_for_attribute(attr)).to eq([:commun])
    end

    it 'retourne [:works] pour un attribut lié uniquement à works' do
      attr = create(:market_attribute, key: 'works_test', category_key: 'c', subcategory_key: 's')
      works_type.market_attributes << attr
      expect(multi_presenter.scopes_for_attribute(attr)).to eq([:works])
    end

    it 'retourne :commun pour un attribut lié à works et services sur un marché works+services+supplies' do
      market3 = build(:public_market)
      market3.market_type_codes = %w[works services supplies]
      market3.save!
      create(:lot, public_market: market3, market_type: works_type)
      create(:lot, public_market: market3, market_type: services_type)
      create(:lot, public_market: market3, market_type: supplies_type)

      attr = create(:market_attribute, key: 'ws_test', category_key: 'c', subcategory_key: 's')
      works_type.market_attributes << attr
      services_type.market_attributes << attr

      presenter3 = described_class.new(market3)
      expect(presenter3.scopes_for_attribute(attr)).to eq([:commun])
    end

    it 'retourne [] si le marché est mono-type' do
      attr = create(:market_attribute, key: 'mono_test', category_key: 'c', subcategory_key: 's')
      expect(presenter.scopes_for_attribute(attr)).to be_empty
    end
  end

  describe '#legend_scopes' do
    let!(:works_type)    { create(:market_type, :works) }
    let!(:services_type) { create(:market_type, :services) }

    let(:multi_market) do
      market = build(:public_market)
      market.market_type_codes = %w[works services]
      market.save!
      market
    end
    let(:multi_presenter) { described_class.new(multi_market) }

    def add_attribute(key, market_types)
      attr = create(:market_attribute, key:, category_key: 'c', subcategory_key: 's', market_types:)
      multi_market.market_attributes << attr
    end

    before do
      create(:lot, public_market: multi_market, market_type: works_type)
      create(:lot, public_market: multi_market, market_type: services_type)
    end

    it 'lists the scopes shown on the selected attributes only' do
      add_attribute('common_legend', [works_type, services_type])
      add_attribute('works_legend', [works_type])

      expect(multi_presenter.legend_scopes).to contain_exactly(:commun, :works)
    end

    it 'ignores attributes the buyer did not select' do
      add_attribute('works_legend', [works_type])
      create(:market_attribute, key: 'services_unselected', category_key: 'c', subcategory_key: 's', market_types: [services_type])

      expect(multi_presenter.legend_scopes).to contain_exactly(:works)
    end

    it 'is empty for a single-type market' do
      market = create(:public_market, market_type_codes: %w[works])
      create_list(:lot, 2, public_market: market, market_type: works_type)
      market.market_attributes << create(:market_attribute, key: 'mono_legend', category_key: 'c', subcategory_key: 's',
        market_types: [works_type])

      expect(described_class.new(market).legend_scopes).to be_empty
    end

    describe '#summary_page_legend_scopes' do
      before do
        add_attribute('common_legend', [works_type, services_type])
        multi_market.market_attributes << create(:market_attribute, key: 'mandatory_works_motif', mandatory: true,
          category_key: 'motifs_exclusion', subcategory_key: 's', market_types: [works_type])
      end

      it 'ignores the mandatory motifs d exclusion the summary page does not list' do
        expect(multi_presenter.summary_page_legend_scopes).to contain_exactly(:commun)
      end

      it 'keeps them in the configuration summary PDF which lists them' do
        expect(multi_presenter.legend_scopes).to contain_exactly(:commun, :works)
      end
    end
  end

  describe '#lot_count_for_scope' do
    let!(:works_type)    { create(:market_type, :works) }
    let!(:services_type) { create(:market_type, :services) }

    let(:multi_market) do
      market = build(:public_market)
      market.market_type_codes = %w[works services]
      market.save!
      market
    end
    let(:multi_presenter) { described_class.new(multi_market) }

    before do
      create(:lot, public_market: multi_market, market_type: works_type)
      create(:lot, public_market: multi_market, market_type: works_type)
      create(:lot, public_market: multi_market, market_type: services_type)
    end

    it 'retourne le total des lots pour :commun' do
      expect(multi_presenter.lot_count_for_scope(:commun)).to eq(3)
    end

    it 'retourne le nombre de lots works pour :works' do
      expect(multi_presenter.lot_count_for_scope(:works)).to eq(2)
    end

    it 'retourne le nombre de lots services pour :services' do
      expect(multi_presenter.lot_count_for_scope(:services)).to eq(1)
    end
  end

  describe '#lots_for_config' do
    it 'returns lots ordered by position with associations eager-loaded' do
      lot1 = create(:lot, public_market:, position: 2)
      lot2 = create(:lot, public_market:, position: 1)
      expect(presenter.lots_for_config).to eq([lot2, lot1])
    end
  end

  describe '#lot_config_step?' do
    before { create(:lot, public_market:) }

    it 'is true when the buyer can configure the lot types' do
      expect(presenter.lot_config_step?).to be true
    end

    it 'is false when the lot types were sent by the platform' do
      public_market.update!(lot_types_locked: true)

      expect(presenter.lot_config_step?).to be false
    end
  end

  describe '#platform_type_banner_text' do
    context 'when no lots have a platform type' do
      before { create(:lot, public_market:, platform_market_type: nil) }

      it 'returns nil' do
        expect(presenter.platform_type_banner_text).to be_nil
      end
    end

    context 'when all lots share the same platform type' do
      before do
        create(:lot, public_market:, platform_market_type: market_type)
        create(:lot, public_market:, platform_market_type: market_type)
      end

      it 'returns the global type banner' do
        text = presenter.platform_type_banner_text
        expect(text).to be_present
        expect(text).to include('plateforme')
      end
    end

    context 'when lots have different platform types' do
      let(:other_type) { create(:market_type, :works) }

      before do
        create(:lot, public_market:, platform_market_type: market_type)
        create(:lot, public_market:, platform_market_type: other_type)
      end

      it 'returns the per-lot type banner' do
        text = presenter.platform_type_banner_text
        expect(text).to be_present
        expect(text).to include('plateforme')
      end
    end
  end

  describe 'with soft-deleted market attributes' do
    let!(:soft_deleted_attribute) do
      attr = create(:market_attribute,
        key: 'soft_deleted_field',
        category_key: 'test_company_identity',
        subcategory_key: 'test_basic_information',
        mandatory: true,
        deleted_at: 1.day.ago)
      market_type.market_attributes << attr
      public_market.market_attributes << attr
      attr
    end

    it 'excludes soft-deleted attributes from all_fields' do
      result = presenter.all_fields_by_category_and_subcategory
      all_field_keys = result.values.flat_map(&:values).flatten

      expect(all_field_keys).not_to include('soft_deleted_field')
      expect(all_field_keys).to include('test_siret')
    end

    it 'excludes soft-deleted attributes from available_mandatory_fields' do
      result = presenter.available_mandatory_fields_by_category_and_subcategory
      all_field_keys = result.values.flat_map(&:values).flatten

      expect(all_field_keys).not_to include('soft_deleted_field')
    end

    it 'excludes soft-deleted attributes from available_optional_fields' do
      soft_deleted_attribute.update!(mandatory: false)

      result = presenter.available_optional_fields_by_category_and_subcategory
      all_field_keys = result.values.flat_map(&:values).flatten

      expect(all_field_keys).not_to include('soft_deleted_field')
    end
  end
end
