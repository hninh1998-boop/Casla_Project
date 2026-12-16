@EndUserText.label: 'Value Help - HTS Code'
@ObjectModel.query.implementedBy: 'ABAP:ZCL_CE_CI_VH'
@ObjectModel.resultSet.sizeCategory: #XS // hiện dạng dropdown trên filter bar
define custom entity zce_ci_vh_hts
{
      @EndUserText.label: 'HTS Code'
  key HTSCode : abap.char(20);
}
